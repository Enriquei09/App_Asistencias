import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../data/attendance_repository.dart';
import '../data/device_services.dart';
import '../data/punch_queue_store.dart';
import '../domain/attendance_models.dart';

final attendanceRepositoryProvider = Provider<AttendanceRepository>(
  (ref) => ApiAttendanceRepository(ref.watch(apiClientProvider)),
);

final punchQueueStoreProvider = Provider<PunchQueueStore>(
  (ref) => LocalPunchQueueStore(),
);

final locationServiceProvider = Provider<LocationService>(
  (ref) => GeolocatorLocationService(),
);

final photoServiceProvider = Provider<PhotoService>(
  (ref) => CameraPhotoService(),
);

/// Reloj inyectable (las pruebas lo fijan).
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Normaliza una fecha al primer día de su mes (clave de los providers family).
DateTime monthKey(DateTime d) => DateTime(d.year, d.month);

/// Horario, checadas y calendario oficial de un mes, con el estado de cada día.
final monthAttendanceProvider =
    FutureProvider.family<List<AttendanceDay>, DateTime>((ref, month) async {
  final repo = ref.watch(attendanceRepositoryProvider);
  final now = ref.watch(clockProvider)();
  final from = DateTime(month.year, month.month);
  final to = DateTime(month.year, month.month + 1, 0);

  // Si el calendario falla, el mes se muestra igual con el cálculo local.
  final calendarFuture = repo
      .fetchCalendar(from, to)
      .then<AttendanceCalendar?>((c) => c, onError: (_) => null);

  final (schedule, punches, calendar) = await (
    repo.fetchSchedule(from, to),
    repo.fetchPunches(from, to),
    calendarFuture,
  ).wait;

  final byDay = <DateTime, List<Punch>>{};
  for (final p in punches) {
    byDay.putIfAbsent(DateUtils.dateOnly(p.localTime), () => []).add(p);
  }

  return [
    for (final s in schedule)
      AttendanceDay.derive(
        schedule: s,
        punches: byDay[s.date] ?? const [],
        now: now,
        official: calendar?.dayOn(s.date),
        holiday: calendar?.holidayOn(s.date),
        absence: calendar?.absenceOn(s.date),
      ),
  ];
});

/// Totales oficiales de una semana, quincena, mes o año. La fecha `null`
/// significa "el periodo de hoy".
final accumulatedProvider = FutureProvider.autoDispose
    .family<Accumulated, (AccumulatedPeriod, DateTime?)>((ref, key) {
  final (period, date) = key;
  return ref
      .watch(attendanceRepositoryProvider)
      .fetchAccumulated(period, date: date);
});

/// Estado de hoy para Inicio. Si no hay conexión, muestra al menos lo que
/// está en la cola local.
final todayAttendanceProvider = Provider<AsyncValue<TodayAttendance>>((ref) {
  final today = DateUtils.dateOnly(ref.watch(clockProvider)());
  final queued = ref
      .watch(punchControllerProvider)
      .queue
      .where((p) => DateUtils.dateOnly(p.deviceTime) == today)
      .toList();

  final month = ref.watch(monthAttendanceProvider(monthKey(today)));
  return switch (month) {
    AsyncData(:final value) => AsyncData(TodayAttendance(
        date: today,
        day: value.where((d) => d.date == today).firstOrNull,
        queued: queued,
      )),
    AsyncError() when queued.isNotEmpty || !month.isLoading => AsyncData(
        TodayAttendance(date: today, day: null, queued: queued),
      ),
    _ => const AsyncLoading(),
  };
});

// ---------------------------------------------------------------------------
// Registro de checadas (con cola sin conexión)
// ---------------------------------------------------------------------------

enum PunchOutcomeKind { sent, queued, rejected }

class PunchOutcome {
  const PunchOutcome(this.kind, {this.message});
  final PunchOutcomeKind kind;
  final String? message;
}

class PunchQueueState {
  const PunchQueueState({
    this.queue = const [],
    this.isSending = false,
    this.rejections = const [],
  });

  final List<PendingPunch> queue;
  final bool isSending;

  /// Checadas que el servidor rechazó en el último envío (para avisar al empleado).
  final List<(PendingPunch, PunchResult)> rejections;

  PunchQueueState copyWith({
    List<PendingPunch>? queue,
    bool? isSending,
    List<(PendingPunch, PunchResult)>? rejections,
  }) =>
      PunchQueueState(
        queue: queue ?? this.queue,
        isSending: isSending ?? this.isSending,
        rejections: rejections ?? this.rejections,
      );
}

final punchControllerProvider =
    NotifierProvider<PunchController, PunchQueueState>(PunchController.new);

class PunchController extends Notifier<PunchQueueState> {
  PunchQueueStore get _store => ref.read(punchQueueStoreProvider);
  AttendanceRepository get _repo => ref.read(attendanceRepositoryProvider);

  Future<void>? _loading;

  @override
  PunchQueueState build() {
    _loading = _load();
    return const PunchQueueState();
  }

  Future<void> _load() async {
    final queue = await _store.load();
    if (!ref.mounted) return;
    state = state.copyWith(queue: queue);
    if (queue.isNotEmpty) await flush();
  }

  /// Captura una checada: la guarda en la cola y trata de enviarla.
  Future<PunchOutcome> register({
    required PunchType type,
    required String uuid,
    LocationFix? location,
    String? photoTempPath,
  }) async {
    await _loading;
    final photo = photoTempPath == null
        ? null
        : await _store.keepPhoto(photoTempPath, uuid);

    final punch = PendingPunch(
      uuid: uuid,
      type: type,
      deviceTime: ref.read(clockProvider)(),
      latitude: location?.latitude,
      longitude: location?.longitude,
      accuracyMeters: location?.accuracyMeters,
      signals: {
        if (location?.isMocked ?? false) 'ubicacion_simulada': true,
      },
      photoPath: photo,
    );

    state = state.copyWith(queue: [...state.queue, punch]);
    await _store.save(state.queue);

    await flush();

    final rejected = state.rejections.where((r) => r.$1.uuid == uuid).firstOrNull;
    if (rejected != null) {
      return PunchOutcome(
        PunchOutcomeKind.rejected,
        message: rejected.$2.reasonLabel,
      );
    }
    final stillQueued = state.queue.any((p) => p.uuid == uuid);
    return PunchOutcome(
      stillQueued ? PunchOutcomeKind.queued : PunchOutcomeKind.sent,
    );
  }

  /// Envía lo que haya en la cola. Si no hay conexión, lo deja para después.
  Future<void> flush() async {
    if (state.isSending || state.queue.isEmpty) return;
    state = state.copyWith(isSending: true, rejections: const []);

    final rejections = <(PendingPunch, PunchResult)>[];
    var remaining = [...state.queue];
    try {
      while (remaining.isNotEmpty) {
        final batch = remaining
            .take(ApiAttendanceRepository.maxBatch)
            .toList();
        final results = await _repo.sendPunches(batch);
        final byUuid = {for (final r in results) r.uuid: r};

        for (final (i, p) in batch.indexed) {
          // Se empareja por uuid y, si no viene, por posición.
          final r = byUuid[p.uuid] ?? (i < results.length ? results[i] : null);
          if (r == null) continue;
          remaining.remove(p);
          if (r.isRejected) rejections.add((p, r));
          await _store.deletePhoto(p.photoPath);
        }
        // Si el servidor no respondió por alguna, se reintenta luego.
        if (remaining.any(batch.contains)) break;
      }
    } catch (_) {
      // Sin conexión o error del servidor: queda en la cola.
    }

    if (!ref.mounted) return;
    state = PunchQueueState(queue: remaining, rejections: rejections);
    await _store.save(remaining);

    // Refresca lo que se muestra con las checadas recién registradas.
    final now = ref.read(clockProvider)();
    ref.invalidate(monthAttendanceProvider(monthKey(now)));
    ref.invalidate(accumulatedProvider);
  }

  void clearRejections() => state = state.copyWith(rejections: const []);
}
