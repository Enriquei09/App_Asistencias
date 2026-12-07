import 'package:flutter/material.dart';

import 'calendar_models.dart';

export 'calendar_models.dart';

/// Un día de `GET /horario`.
class ScheduleDay {
  const ScheduleDay({
    required this.date,
    required this.assigned,
    this.workday = false,
    this.start,
    this.end,
    this.crossesMidnight = false,
    this.timeZone,
    this.floatingZone = false,
    this.commission,
    this.toleranceMinutes = 0,
    this.mealMinutes = 0,
    this.templateName,
  });

  final DateTime date;

  /// `false` si ese día no tiene horario asignado.
  final bool assigned;
  final bool workday;
  final TimeOfDay? start;
  final TimeOfDay? end;
  final bool crossesMidnight;
  final String? timeZone;
  final bool floatingZone;

  /// Centro de trabajo de la comisión, si ese día está comisionado.
  final String? commission;
  final int toleranceMinutes;
  final int mealMinutes;
  final String? templateName;

  bool get isWorkday => assigned && workday && start != null && end != null;

  DateTime? get startAt => start == null
      ? null
      : DateTime(date.year, date.month, date.day, start!.hour, start!.minute);

  DateTime? get endAt => end == null
      ? null
      : DateTime(
          date.year,
          date.month,
          date.day + (crossesMidnight ? 1 : 0),
          end!.hour,
          end!.minute,
        );

  DateTime? get toleranceLimit =>
      startAt?.add(Duration(minutes: toleranceMinutes));

  /// Lugar donde se cumple el turno ese día.
  String? get place => commission;

  factory ScheduleDay.fromJson(Map<String, dynamic> json) {
    TimeOfDay? time(Object? v) {
      if (v is! String || v.length < 5) return null;
      final parts = v.split(':');
      return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
    }

    return ScheduleDay(
      date: DateTime.parse(json['fecha'] as String),
      assigned: json['asignado'] == true,
      workday: json['laborable'] == true,
      start: time(json['entrada']),
      end: time(json['salida']),
      crossesMidnight: json['cruza_medianoche'] == true,
      timeZone: json['zona_horaria'] as String?,
      floatingZone: json['zona_flotante'] == true,
      commission: json['comision'] as String?,
      toleranceMinutes: (json['tolerancia_minutos'] as num?)?.toInt() ?? 0,
      mealMinutes: (json['comida_minutos'] as num?)?.toInt() ?? 0,
      templateName: json['horario'] as String?,
    );
  }
}

enum PunchType {
  entry('entrada', 'Entrada'),
  exit('salida', 'Salida'),
  untyped('sin_tipo', 'Sin tipo');

  const PunchType(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static PunchType fromApi(String? v) =>
      values.firstWhere((t) => t.apiValue == v, orElse: () => untyped);
}

/// Estado de una checada que se mandó a revisión.
enum PunchReview {
  pending('pendiente', 'En revisión'),
  approved('aprobada', 'Aprobada'),
  rejected('rechazada', 'Rechazada');

  const PunchReview(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static PunchReview? fromApi(String? v) =>
      values.where((r) => r.apiValue == v).firstOrNull;
}

/// Una checada de `GET /checadas`.
class Punch {
  const Punch({
    required this.id,
    required this.type,
    required this.registeredAt,
    required this.localTime,
    required this.source,
    this.device,
    this.reliableTime = true,
    this.review,
  });

  final int id;
  final PunchType type;

  /// Instante (UTC) en que quedó registrada.
  final DateTime registeredAt;

  /// Hora local en la zona del centro de trabajo (`hora_local`).
  final DateTime localTime;
  final String source;
  final String? device;
  final bool reliableTime;
  final PunchReview? review;

  /// Una checada rechazada en revisión se conserva, pero no cuenta.
  bool get counts => review != PunchReview.rejected;

  factory Punch.fromJson(Map<String, dynamic> json) => Punch(
        id: (json['id'] as num).toInt(),
        type: PunchType.fromApi(json['tipo'] as String?),
        registeredAt: DateTime.parse(json['registrada_en'] as String),
        // 'Y-m-d H:i:s' sin zona: se interpreta como hora de pared local.
        localTime: DateTime.parse(json['hora_local'] as String),
        source: json['fuente'] as String? ?? '',
        device: json['dispositivo'] as String?,
        reliableTime: json['hora_confiable'] != false,
        review: PunchReview.fromApi(json['revision'] as String?),
      );
}

/// Resultado de una checada en `POST /checadas`.
class PunchResult {
  const PunchResult({
    required this.uuid,
    required this.status,
    this.punchId,
    this.registeredAt,
    this.reason,
    this.errors = const {},
  });

  final String? uuid;

  /// `registrada`, `duplicada` o `rechazada`.
  final String status;
  final int? punchId;
  final DateTime? registeredAt;
  final String? reason;
  final Map<String, List<String>> errors;

  bool get isAccepted => status == 'registrada' || status == 'duplicada';
  bool get isRejected => status == 'rechazada';

  static const reasons = {
    'datos_invalidos': 'Datos inválidos',
    'foto_requerida': 'Tu política de checada exige foto',
    'ubicacion_requerida': 'Tu política de checada exige ubicación',
    'forma_identificacion_no_permitida':
        'Tu política no permite checar desde la app',
    'forma_identificacion_desconocida': 'Forma de identificación desconocida',
    'empleado_no_encontrado': 'No se encontró al empleado',
    'empleado_dado_de_baja': 'Tu relación laboral no está vigente',
    'consentimiento_pendiente':
        'Falta confirmar tu consentimiento. Acude a Recursos Humanos',
    'sin_relacion_laboral_vigente':
        'Tu cuenta no tiene una relación laboral vigente',
  };

  String get reasonLabel {
    final base = reasons[reason] ?? reason ?? 'Checada rechazada';
    final detail = errors.values.expand((e) => e).firstOrNull;
    return detail == null ? base : '$base: $detail';
  }

  factory PunchResult.fromJson(Map<String, dynamic> json) {
    final errors = json['errores'];
    return PunchResult(
      uuid: json['uuid'] as String?,
      status: json['estado'] as String? ?? 'rechazada',
      punchId: (json['checada_id'] as num?)?.toInt(),
      registeredAt: json['registrada_en'] == null
          ? null
          : DateTime.parse(json['registrada_en'] as String),
      reason: json['motivo'] as String?,
      errors: errors is Map
          ? {
              for (final e in errors.entries)
                e.key.toString(): [
                  for (final m in (e.value as List? ?? const [])) '$m',
                ],
            }
          : const {},
    );
  }
}

/// Checada capturada en el teléfono, aún sin confirmar por el servidor.
/// Se guarda en la cola local para enviarse aunque no haya conexión.
class PendingPunch {
  const PendingPunch({
    required this.uuid,
    required this.type,
    required this.deviceTime,
    this.latitude,
    this.longitude,
    this.accuracyMeters,
    this.signals = const {},
    this.photoPath,
  });

  /// Idempotencia: reenviar el mismo uuid no duplica la checada.
  final String uuid;
  final PunchType type;
  final DateTime deviceTime;
  final double? latitude;
  final double? longitude;
  final int? accuracyMeters;

  /// Señales de seguridad (p. ej. ubicación simulada).
  final Map<String, Object> signals;
  final String? photoPath;

  /// Campos de la checada para la API (sin la foto).
  Map<String, Object> toApiFields() => {
        'uuid': uuid,
        'tipo': type.apiValue,
        'hora_dispositivo': deviceTime.toUtc().toIso8601String(),
        'forma_identificacion': 'app_personal',
        'latitud': ?latitude,
        'longitud': ?longitude,
        'precision_metros': ?accuracyMeters,
        if (signals.isNotEmpty) 'senales': signals,
      };

  Map<String, Object?> toJson() => {
        'uuid': uuid,
        'tipo': type.apiValue,
        'hora': deviceTime.toUtc().toIso8601String(),
        'lat': latitude,
        'lng': longitude,
        'precision': accuracyMeters,
        'senales': signals,
        'foto': photoPath,
      };

  factory PendingPunch.fromJson(Map<String, dynamic> json) => PendingPunch(
        uuid: json['uuid'] as String,
        type: PunchType.fromApi(json['tipo'] as String?),
        deviceTime: DateTime.parse(json['hora'] as String).toLocal(),
        latitude: (json['lat'] as num?)?.toDouble(),
        longitude: (json['lng'] as num?)?.toDouble(),
        accuracyMeters: (json['precision'] as num?)?.toInt(),
        signals: Map<String, Object>.from(json['senales'] as Map? ?? const {}),
        photoPath: json['foto'] as String?,
      );
}

/// Estado de un día. Si el sistema ya calculó la jornada (`GET /calendario`)
/// se usa esa; si no (hoy, o un backend sin calendario), se estima en el
/// teléfono con el horario y las checadas.
enum DayStatus {
  attendance('Asistencia'),
  late('Retardo'),
  incident('Con incidencia'),
  absence('Falta'),
  justified('Justificado'),
  holiday('Festivo'),
  rest('Descanso'),
  pending('Pendiente'),
  upcoming('Próximo'),
  unassigned('Sin horario');

  const DayStatus(this.label);
  final String label;
}

class AttendanceDay {
  const AttendanceDay({
    required this.date,
    required this.schedule,
    required this.status,
    this.punches = const [],
    this.entry,
    this.exit,
    this.lateMinutes = 0,
    this.official,
    this.holiday,
    this.absence,
  });

  final DateTime date;
  final ScheduleDay schedule;
  final DayStatus status;
  final List<Punch> punches;
  final Punch? entry;
  final Punch? exit;
  final int lateMinutes;

  /// La jornada calculada por el sistema, si ya existe.
  final OfficialDay? official;
  final Holiday? holiday;

  /// Vacaciones, permiso o incapacidad que cubre el día.
  final Absence? absence;

  /// `true` si el estado viene del sistema y no de un cálculo del teléfono.
  bool get isOfficial => official != null || absence != null || holiday != null;

  /// Texto del estado: el nombre de la ausencia o del festivo si los hay.
  String get label => switch (status) {
        DayStatus.justified => absence?.typeName ?? status.label,
        DayStatus.holiday => holiday?.name ?? status.label,
        _ => status.label,
      };

  bool get hasPunchInReview =>
      punches.any((p) => p.review == PunchReview.pending);

  /// Calcula el estado del día. [now] se inyecta para poder probarlo.
  /// [official], [holiday] y [absence] vienen de `GET /calendario` y mandan
  /// sobre el cálculo local.
  factory AttendanceDay.derive({
    required ScheduleDay schedule,
    required List<Punch> punches,
    required DateTime now,
    OfficialDay? official,
    Holiday? holiday,
    Absence? absence,
  }) {
    final date = schedule.date;
    final today = DateUtils.dateOnly(now);
    final counted = punches.where((p) => p.counts).toList()
      ..sort((a, b) => a.localTime.compareTo(b.localTime));

    final entry = counted.where((p) => p.type == PunchType.entry).firstOrNull ??
        counted.where((p) => p.type == PunchType.untyped).firstOrNull;
    final exits = counted.where((p) => p.type == PunchType.exit).toList();
    final untypedLast = counted.length > 1 &&
            counted.last.type == PunchType.untyped &&
            counted.last != entry
        ? counted.last
        : null;
    final exit = exits.lastOrNull ?? untypedLast;

    DayStatus status;
    var late = 0;
    if (!schedule.assigned) {
      status = DayStatus.unassigned;
    } else if (!schedule.isWorkday) {
      status = DayStatus.rest;
    } else if (entry != null) {
      final limit = schedule.toleranceLimit!;
      if (entry.localTime.isAfter(limit)) {
        late = entry.localTime.difference(schedule.startAt!).inMinutes;
        status = DayStatus.late;
      } else {
        status = DayStatus.attendance;
      }
    } else if (date.isAfter(today)) {
      status = DayStatus.upcoming;
    } else if (date == today) {
      status = DayStatus.pending;
    } else {
      status = DayStatus.absence;
    }

    // Lo oficial manda sobre el cálculo local.
    if (absence != null) {
      status = DayStatus.justified;
      late = 0;
    } else if (official != null) {
      if (official.isAbsence) {
        status = official.justified.contains('falta')
            ? DayStatus.justified
            : DayStatus.absence;
      } else if (official.isLate) {
        status = DayStatus.late;
      } else if (official.hasIncident) {
        status = DayStatus.incident;
      } else {
        status = DayStatus.attendance;
      }
      late = official.lateMinutes;
    } else if (holiday != null && entry == null) {
      status = DayStatus.holiday;
    }

    return AttendanceDay(
      date: date,
      schedule: schedule,
      status: status,
      punches: punches,
      entry: entry,
      exit: exit,
      lateMinutes: late,
      official: official,
      holiday: holiday,
      absence: absence,
    );
  }
}

/// Lo que se ve en Inicio: el turno de hoy y sus checadas.
class TodayAttendance {
  const TodayAttendance({
    required this.date,
    required this.day,
    this.queued = const [],
  });

  final DateTime date;

  /// Nulo si no se pudo cargar el horario (p. ej. sin conexión).
  final AttendanceDay? day;

  /// Checadas de hoy capturadas sin conexión que siguen en la cola.
  final List<PendingPunch> queued;

  ScheduleDay? get schedule => day?.schedule;

  DateTime? get entryTime =>
      day?.entry?.localTime ??
      queued.where((p) => p.type == PunchType.entry).firstOrNull?.deviceTime;

  DateTime? get exitTime =>
      day?.exit?.localTime ??
      queued.where((p) => p.type == PunchType.exit).lastOrNull?.deviceTime;

  bool get hasEntry => entryTime != null;
  bool get hasExit => exitTime != null;
  bool get hasQueued => queued.isNotEmpty;
}
