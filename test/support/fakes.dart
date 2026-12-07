import 'package:app_asistencias/core/api/api_exception.dart';
import 'package:app_asistencias/features/alerts/application/alerts_providers.dart';
import 'package:app_asistencias/features/alerts/data/alerts_repository.dart';
import 'package:app_asistencias/features/alerts/domain/alert_models.dart';
import 'package:app_asistencias/features/attendance/application/attendance_providers.dart';
import 'package:app_asistencias/features/attendance/data/attendance_repository.dart';
import 'package:app_asistencias/features/attendance/data/device_services.dart';
import 'package:app_asistencias/features/attendance/data/punch_queue_store.dart';
import 'package:app_asistencias/features/attendance/domain/attendance_models.dart';
import 'package:app_asistencias/features/attendance/domain/conformity.dart';
import 'package:app_asistencias/features/auth/application/auth_controller.dart';
import 'package:app_asistencias/features/auth/data/auth_repository.dart';
import 'package:app_asistencias/features/auth/domain/legal_document.dart';
import 'package:app_asistencias/features/auth/domain/profile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// Respuesta de `GET /yo` como la manda el backend.
Map<String, dynamic> yoJson({
  int avisosPendientes = 0,
  bool exigeFoto = false,
  bool exigeGeocerca = true,
}) =>
    {
      'usuario': {'id': 7, 'nombre': 'Enrique Rubio', 'email': 'enrique@empresa.mx'},
      'empleado': {
        'relacion_laboral_id': 3,
        'numero_empleado': '000123',
        'nombre': 'Enrique Rubio Pérez',
        'puesto': 'Analista',
        'area': 'Sistemas',
        'centro_trabajo': 'Oficina Central',
        'zona_horaria': 'America/Mexico_City',
        'fecha_alta': '2024-01-15',
        'consentimiento_pendiente': false,
      },
      'avisos_pendientes': avisosPendientes,
      'politica': {
        'id': 1,
        'nombre': 'Oficina',
        'formas_identificacion': ['app_personal'],
        'exige_foto': exigeFoto,
        'exige_geocerca': exigeGeocerca,
        'exige_reconocimiento_facial': false,
        'plazo_sin_conexion_horas': 72,
      },
    };

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.mustChangePassword = false, this.pendingNotices = 0});

  bool mustChangePassword;
  int pendingNotices;
  bool hasToken = false;
  final accepted = <int>{};

  @override
  Future<bool> hasSession() async => hasToken;

  @override
  Future<bool> signIn({required String email, required String password}) async {
    if (password == 'mala') {
      throw const ApiException(
        'Estas credenciales no coinciden con nuestros registros.',
        statusCode: 422,
      );
    }
    hasToken = true;
    return mustChangePassword;
  }

  @override
  Future<void> signOut() async => hasToken = false;

  @override
  Future<Profile> fetchProfile() async {
    if (mustChangePassword) {
      throw const ApiException('Debes elegir tu contraseña.',
          statusCode: 403, code: 'cambio_contrasena');
    }
    return Profile.fromJson(yoJson(avisosPendientes: pendingNotices));
  }

  @override
  Future<Profile?> cachedProfile() async => null;

  @override
  Future<void> changePassword({
    required String current,
    required String password,
    required String confirmation,
  }) async {
    mustChangePassword = false;
  }

  @override
  Future<List<LegalDocument>> fetchNotices() async => [
        for (final id in [1, 2])
          LegalDocument(
            id: id,
            type: id == 1 ? 'aviso_privacidad' : 'acuerdo_registro',
            typeLabel: id == 1 ? 'Aviso de privacidad' : 'Acuerdo de registro',
            version: '1.0',
            title: id == 1 ? 'Aviso de privacidad' : 'Acuerdo de registro',
            content: 'Contenido del documento.',
            accepted: accepted.contains(id),
          ),
      ];

  @override
  Future<void> acceptNotice(int versionId) async {
    accepted.add(versionId);
    if (accepted.length == 2) pendingNotices = 0;
  }
}

/// API de asistencia en memoria. Turno 09:00–18:00 de lunes a viernes.
class FakeAttendanceRepository implements AttendanceRepository {
  FakeAttendanceRepository({required this.now});

  final DateTime now;
  final punches = <Punch>[];
  final sent = <List<PendingPunch>>[];
  final conformities = <Conformity>[];
  final answers = <(int, bool, String?)>[];

  /// Simula no tener conexión.
  bool offline = false;

  /// Motivo con el que se rechazan las checadas (p. ej. `foto_requerida`).
  String? rejectWith;

  static const _network = ApiException('Sin conexión', isNetwork: true);

  @override
  Future<List<ScheduleDay>> fetchSchedule(DateTime from, DateTime to) async {
    if (offline) throw _network;
    return [
      for (var d = from; !d.isAfter(to); d = DateTime(d.year, d.month, d.day + 1))
        d.weekday >= DateTime.saturday
            ? ScheduleDay(date: d, assigned: true)
            : ScheduleDay(
                date: d,
                assigned: true,
                workday: true,
                start: const TimeOfDay(hour: 9, minute: 0),
                end: const TimeOfDay(hour: 18, minute: 0),
                toleranceMinutes: 10,
                templateName: 'Oficina L-V',
              ),
    ];
  }

  @override
  Future<List<Punch>> fetchPunches(DateTime from, DateTime to) async {
    if (offline) throw _network;
    return punches
        .where((p) =>
            !p.localTime.isBefore(from) &&
            p.localTime.isBefore(DateTime(to.year, to.month, to.day + 1)))
        .toList();
  }

  /// Lo que devuelve `GET /calendario` (vacío por defecto).
  List<Holiday> holidays = [];
  List<Absence> absences = [];
  List<OfficialDay> officialDays = [];

  /// Totales de `GET /acumulado`.
  Map<String, int> accumulatedTotals = {'dias': 15, 'a_tiempo': 13, 'retardos': 2};
  final accumulatedQueries = <(AccumulatedPeriod, DateTime?)>[];

  @override
  Future<AttendanceCalendar> fetchCalendar(DateTime from, DateTime to) async {
    if (offline) throw _network;
    bool inRange(DateTime d) => !d.isBefore(from) && !d.isAfter(to);
    return AttendanceCalendar(
      from: from,
      to: to,
      holidays: holidays.where((h) => inRange(h.date)).toList(),
      absences: absences
          .where((a) => !a.to.isBefore(from) && !a.from.isAfter(to))
          .toList(),
      days: officialDays.where((d) => inRange(d.date)).toList(),
    );
  }

  @override
  Future<Accumulated> fetchAccumulated(
    AccumulatedPeriod period, {
    DateTime? date,
  }) async {
    if (offline) throw _network;
    accumulatedQueries.add((period, date));
    final d = DateUtils.dateOnly(date ?? now);
    final (from, to) = switch (period) {
      AccumulatedPeriod.week => (
          DateTime(d.year, d.month, d.day - d.weekday + 1),
          DateTime(d.year, d.month, d.day - d.weekday + 7),
        ),
      AccumulatedPeriod.fortnight => d.day <= 15
          ? (DateTime(d.year, d.month), DateTime(d.year, d.month, 15))
          : (DateTime(d.year, d.month, 16), DateTime(d.year, d.month + 1, 0)),
      AccumulatedPeriod.month =>
        (DateTime(d.year, d.month), DateTime(d.year, d.month + 1, 0)),
      AccumulatedPeriod.year => (DateTime(d.year), DateTime(d.year, 12, 31)),
    };
    return Accumulated(
      period: period,
      from: from,
      to: to,
      totals: accumulatedTotals,
    );
  }

  @override
  Future<List<PunchResult>> sendPunches(List<PendingPunch> batch) async {
    if (offline) throw _network;
    sent.add(batch);
    final results = <PunchResult>[];
    for (final p in batch) {
      if (rejectWith != null) {
        results.add(
          PunchResult(uuid: p.uuid, status: 'rechazada', reason: rejectWith),
        );
        continue;
      }
      punches.add(Punch(
        id: punches.length + 1,
        type: p.type,
        registeredAt: p.deviceTime.toUtc(),
        localTime: p.deviceTime,
        source: 'app',
      ));
      results.add(PunchResult(
        uuid: p.uuid,
        status: 'registrada',
        punchId: punches.length,
      ));
    }
    return results;
  }

  @override
  Future<List<Conformity>> fetchConformities() async {
    if (offline) throw _network;
    return List.of(conformities);
  }

  @override
  Future<ConformityStatus> answerConformity(
    int id, {
    required bool agree,
    String? reason,
  }) async {
    answers.add((id, agree, reason));
    final i = conformities.indexWhere((c) => c.id == id);
    final c = conformities[i];
    final status = agree ? ConformityStatus.agreed : ConformityStatus.rejected;
    conformities[i] = Conformity(
      id: c.id,
      status: status,
      from: c.from,
      to: c.to,
      payGroup: c.payGroup,
      punchCount: c.punchCount,
      totals: c.totals,
      reason: reason,
      answeredAt: now,
    );
    return status;
  }
}

class MemoryPunchQueueStore implements PunchQueueStore {
  List<PendingPunch> saved = [];

  @override
  Future<List<PendingPunch>> load() async => List.of(saved);

  @override
  Future<void> save(List<PendingPunch> queue) async => saved = List.of(queue);

  @override
  Future<String> keepPhoto(String tempPath, String uuid) async => tempPath;

  @override
  Future<void> deletePhoto(String? path) async {}
}

class FakeLocationService implements LocationService {
  @override
  Future<LocationFix> current() async => LocationFix(
        latitude: 19.4326,
        longitude: -99.1332,
        accuracyMeters: 8,
        timestamp: DateTime(2026, 11, 23, 8, 50),
        isMocked: false,
      );

  @override
  Future<void> openSettings() async {}
}

class FakePhotoService implements PhotoService {
  @override
  Future<String?> takeSelfie() async => null;
}

class MemoryAlertsStore implements AlertsLocalStore {
  Set<String> ids = {};
  AlertSettings saved = const AlertSettings();

  @override
  Future<Set<String>> readIds() async => ids;

  @override
  Future<void> saveReadIds(Set<String> v) async => ids = v;

  @override
  Future<AlertSettings> settings() async => saved;

  @override
  Future<void> saveSettings(AlertSettings s) async => saved = s;
}

/// Overrides para correr la app sin red, GPS, cámara ni almacenamiento.
List<Override> testOverrides({
  required DateTime now,
  required FakeAuthRepository auth,
  required FakeAttendanceRepository attendance,
  MemoryPunchQueueStore? queue,
}) =>
    [
      clockProvider.overrideWithValue(() => now),
      authRepositoryProvider.overrideWithValue(auth),
      attendanceRepositoryProvider.overrideWithValue(attendance),
      punchQueueStoreProvider.overrideWithValue(queue ?? MemoryPunchQueueStore()),
      locationServiceProvider.overrideWithValue(FakeLocationService()),
      photoServiceProvider.overrideWithValue(FakePhotoService()),
      alertsLocalStoreProvider.overrideWithValue(MemoryAlertsStore()),
    ];
