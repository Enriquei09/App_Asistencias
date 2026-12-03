import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/date_formats.dart';
import '../../attendance/application/attendance_providers.dart';
import '../../attendance/application/conformity_providers.dart';
import '../../attendance/domain/attendance_models.dart';
import '../data/alerts_repository.dart';
import '../domain/alert_models.dart';

final alertsLocalStoreProvider = Provider<AlertsLocalStore>(
  (ref) => PrefsAlertsLocalStore(),
);

/// Ids de alertas leídas (persistidos).
final alertReadIdsProvider =
    NotifierProvider<AlertReadIdsController, Set<String>>(
  AlertReadIdsController.new,
);

class AlertReadIdsController extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    Future.microtask(() async {
      final saved = await ref.read(alertsLocalStoreProvider).readIds();
      if (ref.mounted) state = {...state, ...saved};
    });
    return const {};
  }

  void markAsRead(String id) {
    if (state.contains(id)) return;
    state = {...state, id};
    ref.read(alertsLocalStoreProvider).saveReadIds(state);
  }
}

/// "Recordarme más tarde" del recordatorio de salida (solo en la app abierta).
final exitReminderSnoozeProvider =
    NotifierProvider<SnoozeController, DateTime?>(SnoozeController.new);

class SnoozeController extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;

  void snooze(Duration d) => state = ref.read(clockProvider)().add(d);
}

final alertSettingsProvider =
    NotifierProvider<AlertSettingsController, AlertSettings>(
  AlertSettingsController.new,
);

class AlertSettingsController extends Notifier<AlertSettings> {
  @override
  AlertSettings build() {
    Future.microtask(() async {
      final saved = await ref.read(alertsLocalStoreProvider).settings();
      if (ref.mounted) state = saved;
    });
    return const AlertSettings();
  }

  void update(AlertSettings Function(AlertSettings) change) {
    state = change(state);
    ref.read(alertsLocalStoreProvider).saveSettings(state);
  }
}

/// Emite cada minuto para que las alertas por hora (entrada/salida) aparezcan
/// sin necesidad de que cambie otro dato.
final minuteTickerProvider = StreamProvider<int>(
  (ref) => Stream.periodic(const Duration(minutes: 1), (i) => i),
);

String _ymd(DateTime d) => '${d.year}-${d.month}-${d.day}';

/// Alertas calculadas a partir de los datos reales. Se recalculan solas
/// cuando cambian el horario, las checadas, la cola o las conformidades.
final alertsProvider = Provider<AsyncValue<List<AlertItem>>>((ref) {
  ref.watch(minuteTickerProvider);
  final now = ref.watch(clockProvider)();
  final today = DateUtils.dateOnly(now);
  final monthAsync = ref.watch(monthAttendanceProvider(monthKey(today)));
  final todayAsync = ref.watch(todayAttendanceProvider);
  final queue = ref.watch(punchControllerProvider);
  final conformities = ref.watch(conformitiesProvider).value ?? const [];
  final settings = ref.watch(alertSettingsProvider);
  final readIds = ref.watch(alertReadIdsProvider);
  final snoozedUntil = ref.watch(exitReminderSnoozeProvider);

  if (monthAsync.isLoading && !monthAsync.hasValue && queue.queue.isEmpty) {
    return const AsyncLoading();
  }

  final alerts = <AlertItem>[];
  final todayInfo = todayAsync.value;
  final schedule = todayInfo?.schedule;

  // Entrada: desde 15 min antes del turno hasta la salida, si no ha checado.
  if (schedule != null &&
      schedule.isWorkday &&
      todayInfo != null &&
      !todayInfo.hasEntry) {
    final start = schedule.startAt!;
    final limit = schedule.toleranceLimit!;
    final beforeEntry = !now.isBefore(start.subtract(const Duration(minutes: 15)));
    final afterTolerance = now.isAfter(limit);
    final show = now.isBefore(schedule.endAt!) &&
        ((beforeEntry && !afterTolerance && settings.beforeEntry) ||
            (afterTolerance && settings.toleranceExpired));
    if (show) {
      alerts.add(AlertItem(
        id: 'entrada-${_ymd(today)}',
        type: AlertType.lateEntry,
        title: afterTolerance
            ? 'Venció tu tolerancia'
            : '¡Registra tu entrada!',
        message: 'Tu entrada es a las ${DateFormats.timeOfDay(schedule.start!)} '
            'y aún no registras asistencia.',
        createdAt: afterTolerance ? limit : start.subtract(const Duration(minutes: 15)),
        isPending: true,
        relatedDate: today,
        scheduledAt: start,
      ));
    }
  }

  // Salida: a partir de la hora de salida, si hay entrada y no salida.
  if (settings.exitReminder &&
      schedule != null &&
      schedule.isWorkday &&
      todayInfo != null &&
      todayInfo.hasEntry &&
      !todayInfo.hasExit &&
      !now.isBefore(schedule.endAt!) &&
      (snoozedUntil == null || now.isAfter(snoozedUntil))) {
    alerts.add(AlertItem(
      id: 'salida-${_ymd(today)}',
      type: AlertType.exitReminder,
      title: 'Recordatorio de salida',
      message: 'Aún no has registrado tu salida de hoy.',
      createdAt: schedule.endAt!,
      isPending: true,
      relatedDate: today,
      scheduledAt: schedule.endAt,
    ));
  }

  // Cola sin conexión.
  if (queue.queue.isNotEmpty) {
    final n = queue.queue.length;
    alerts.add(AlertItem(
      id: 'cola-${queue.queue.first.uuid}',
      type: AlertType.offlineQueue,
      title: n == 1 ? '1 checada sin enviar' : '$n checadas sin enviar',
      message: 'Se enviarán automáticamente cuando haya conexión.',
      createdAt: queue.queue.first.deviceTime,
      isPending: true,
    ));
  }

  // Rechazadas al enviar.
  for (final (punch, result) in queue.rejections) {
    alerts.add(AlertItem(
      id: 'rechazo-${punch.uuid}',
      type: AlertType.punchRejected,
      title: '${punch.type.label} no registrada',
      message: result.reasonLabel,
      createdAt: punch.deviceTime,
      isPending: true,
      relatedDate: DateUtils.dateOnly(punch.deviceTime),
      registeredAt: punch.deviceTime,
    ));
  }

  // Conformidades por responder.
  for (final c in conformities.where((c) => c.isPending)) {
    alerts.add(AlertItem(
      id: 'conformidad-${c.id}',
      type: AlertType.conformity,
      title: 'Confirma tu periodo',
      message: 'Revisa tu registro del ${DateFormats.range(c.from, c.to)} y '
          'responde tu conformidad.',
      createdAt: c.to.add(const Duration(days: 1, hours: 8)),
      isPending: true,
      conformityId: c.id,
    ));
  }

  // Retardos estimados y checadas en revisión de los últimos 7 días.
  final recent = (monthAsync.value ?? const <AttendanceDay>[]).where(
    (d) => !d.date.isAfter(today) && today.difference(d.date).inDays < 7,
  );
  for (final d in recent) {
    if (d.status == DayStatus.late && d.entry != null) {
      alerts.add(AlertItem(
        id: 'retardo-${d.entry!.id}',
        type: AlertType.incident,
        title: 'Retardo registrado',
        message: 'Tu entrada fue a las ${DateFormats.time(d.entry!.localTime)} '
            '(${d.lateMinutes} min después de tu horario).',
        createdAt: d.entry!.localTime,
        relatedDate: d.date,
        scheduledAt: d.schedule.startAt,
        registeredAt: d.entry!.localTime,
        minutes: d.lateMinutes,
      ));
    }
    for (final p in d.punches.where((p) => p.review != null)) {
      final review = p.review!;
      if (review == PunchReview.approved) continue;
      alerts.add(AlertItem(
        id: 'revision-${p.id}-${review.apiValue}',
        type: AlertType.punchReview,
        title: review == PunchReview.pending
            ? 'Checada en revisión'
            : 'Checada rechazada en revisión',
        message: review == PunchReview.pending
            ? 'Tu ${p.type.label.toLowerCase()} de las '
                '${DateFormats.time(p.localTime)} se está revisando (ubicación, '
                'hora o foto). Mientras tanto no cuenta.'
            : 'Tu ${p.type.label.toLowerCase()} de las '
                '${DateFormats.time(p.localTime)} no se tomará en cuenta.',
        createdAt: p.localTime,
        relatedDate: d.date,
        registeredAt: p.localTime,
      ));
    }
  }

  alerts.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return AsyncData([
    for (final a in alerts) a.withRead(readIds.contains(a.id)),
  ]);
});

final alertByIdProvider = Provider.family<AlertItem?, String>((ref, id) {
  final alerts = ref.watch(alertsProvider).value ?? const [];
  return alerts.where((a) => a.id == id).firstOrNull;
});

final unreadAlertsCountProvider = Provider<int>((ref) {
  final alerts = ref.watch(alertsProvider).value ?? const [];
  return alerts.where((a) => !a.isRead).length;
});
