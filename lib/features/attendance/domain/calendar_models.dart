import 'package:flutter/material.dart';

DateTime _date(Object? v) => DateUtils.dateOnly(DateTime.parse(v as String));

int _int(Object? v) => (v as num?)?.toInt() ?? 0;

List<String> _strings(Object? v) => [
      for (final e in (v as List? ?? const []))
        if (e is String) e,
    ];

/// Color de cada `tono` de la web (paleta de Tailwind, tono 500).
const Map<String, Color> toneColors = {
  'cielo': Color(0xFF0EA5E9),
  'ambar': Color(0xFFF59E0B),
  'violeta': Color(0xFF8B5CF6),
  'esmeralda': Color(0xFF10B981),
  'naranja': Color(0xFFF97316),
  'cian': Color(0xFF06B6D4),
  'rosa': Color(0xFFF43F5E),
  'lima': Color(0xFF84CC16),
  'indigo': Color(0xFF6366F1),
  'fucsia': Color(0xFFD946EF),
};

/// Un día festivo de `GET /calendario`.
class Holiday {
  const Holiday({
    required this.date,
    required this.name,
    this.type,
    this.typeLabel,
  });

  final DateTime date;
  final String name;
  final String? type;
  final String? typeLabel;

  factory Holiday.fromJson(Map<String, dynamic> json) => Holiday(
        date: _date(json['fecha']),
        name: json['nombre'] as String? ?? 'Día festivo',
        type: json['tipo'] as String?,
        typeLabel: json['tipo_etiqueta'] as String?,
      );
}

/// Ausencia que cubre una falta (vacaciones, permiso, incapacidad...).
class Absence {
  const Absence({
    required this.id,
    required this.typeKey,
    required this.typeName,
    required this.tone,
    required this.from,
    required this.to,
    required this.days,
  });

  final int id;
  final String typeKey;
  final String typeName;

  /// Nombre del color en la web (`cielo`, `ambar`...).
  final String tone;
  final DateTime from;
  final DateTime to;
  final int days;

  Color get color => toneColors[tone] ?? const Color(0xFF64748B);

  bool covers(DateTime day) => !day.isBefore(from) && !day.isAfter(to);

  factory Absence.fromJson(Map<String, dynamic> json) => Absence(
        id: _int(json['id']),
        typeKey: json['tipo_clave'] as String? ?? '',
        typeName: json['tipo_nombre'] as String? ?? 'Ausencia',
        tone: json['tono'] as String? ?? '',
        from: _date(json['desde']),
        to: _date(json['hasta']),
        days: _int(json['dias']),
      );
}

/// Una incidencia del día (`retardo`, `omision_salida`...) con su etiqueta.
class DayIncident {
  const DayIncident(this.value, this.label);

  final String value;
  final String label;
}

/// Jornada ya calculada por el sistema (falta o asistencia). Es lo oficial.
class OfficialDay {
  const OfficialDay({
    required this.date,
    required this.status,
    required this.statusLabel,
    this.mark,
    this.schedule,
    this.entry,
    this.exit,
    this.lateMinutes = 0,
    this.earlyLeaveMinutes = 0,
    this.workedMinutes = 0,
    this.extraAuthorizedMinutes = 0,
    this.isHoliday = false,
    this.incidents = const [],
    this.justified = const [],
    this.toJustify = const [],
  });

  final DateTime date;

  /// `asistencia`, `en_curso` o `falta`.
  final String status;
  final String statusLabel;

  /// `a_tiempo` o `incidencia` (solo en asistencias).
  final String? mark;

  /// "09:00 – 18:00" en la zona del centro.
  final String? schedule;

  /// "08:57" en la zona del centro.
  final String? entry;
  final String? exit;
  final int lateMinutes;
  final int earlyLeaveMinutes;
  final int workedMinutes;
  final int extraAuthorizedMinutes;
  final bool isHoliday;
  final List<DayIncident> incidents;

  /// Conceptos ya justificados (`falta`, `retardo`...).
  final List<String> justified;

  /// Conceptos que aún se pueden justificar.
  final List<String> toJustify;

  bool get isAbsence => status == 'falta';
  bool get isInProgress => status == 'en_curso';
  bool get isLate =>
      lateMinutes > 0 ||
      incidents.any((i) => i.value == 'retardo' || i.value == 'retardo_como_falta');
  bool get hasIncident => mark == 'incidencia' || isLate;

  factory OfficialDay.fromJson(Map<String, dynamic> json) => OfficialDay(
        date: _date(json['fecha']),
        status: json['estado'] as String? ?? '',
        statusLabel: json['estado_etiqueta'] as String? ?? '',
        mark: json['marca'] as String?,
        schedule: json['horario'] as String?,
        entry: json['entrada'] as String?,
        exit: json['salida'] as String?,
        lateMinutes: _int(json['minutos_retardo']),
        earlyLeaveMinutes: _int(json['minutos_salida_anticipada']),
        workedMinutes: _int(json['minutos_trabajados']),
        extraAuthorizedMinutes: _int(json['minutos_extra_autorizados']),
        isHoliday: json['es_festivo'] == true,
        incidents: [
          for (final i in (json['incidencias'] as List? ?? const []))
            if (i is Map)
              DayIncident('${i['valor']}', '${i['etiqueta'] ?? i['valor']}')
            else
              DayIncident('$i', '$i'),
        ],
        justified: _strings(json['justificadas']),
        toJustify: _strings(json['por_justificar']),
      );
}

/// `GET /calendario`: festivos, ausencias, faltas y asistencias de un rango
/// (máximo 42 días).
class AttendanceCalendar {
  const AttendanceCalendar({
    required this.from,
    required this.to,
    this.holidays = const [],
    this.absences = const [],
    this.days = const [],
  });

  /// Máximo de días por consulta.
  static const maxDays = 42;

  final DateTime from;
  final DateTime to;
  final List<Holiday> holidays;
  final List<Absence> absences;

  /// Faltas y asistencias juntas.
  final List<OfficialDay> days;

  Holiday? holidayOn(DateTime d) =>
      holidays.where((h) => h.date == d).firstOrNull;

  Absence? absenceOn(DateTime d) =>
      absences.where((a) => a.covers(d)).firstOrNull;

  OfficialDay? dayOn(DateTime d) => days.where((o) => o.date == d).firstOrNull;

  factory AttendanceCalendar.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>> list(String key) => [
          for (final e in (json[key] as List? ?? const []))
            Map<String, dynamic>.from(e as Map),
        ];
    return AttendanceCalendar(
      from: _date(json['desde']),
      to: _date(json['hasta']),
      holidays: list('festivos').map(Holiday.fromJson).toList(),
      absences: list('ausencias').map(Absence.fromJson).toList(),
      days: [
        ...list('faltas').map(OfficialDay.fromJson),
        ...list('asistencias').map(OfficialDay.fromJson),
      ],
    );
  }
}

/// Periodo del acumulado.
enum AccumulatedPeriod {
  week('semana', 'Semana'),
  fortnight('quincena', 'Quincena'),
  month('mes', 'Mes'),
  year('anio', 'Año');

  const AccumulatedPeriod(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static AccumulatedPeriod fromApi(String? v) =>
      values.firstWhere((p) => p.apiValue == v, orElse: () => month);
}

/// `GET /acumulado`: los totales del reporte de asistencia de la web.
class Accumulated {
  const Accumulated({
    required this.period,
    required this.from,
    required this.to,
    required this.totals,
  });

  /// Claves en el orden en que se muestran, con su etiqueta.
  static const labels = {
    'dias': 'Días',
    'a_tiempo': 'A tiempo',
    'retardos': 'Retardos',
    'minutos_retardo': 'Minutos de retardo',
    'faltas': 'Faltas',
    'faltas_sin_justificar': 'Faltas sin justificar',
    'omisiones': 'Omisiones de checada',
    'salidas_anticipadas': 'Salidas antes de hora',
    'salidas_despues': 'Salidas después de hora',
    'minutos_trabajados': 'Horas trabajadas',
    'extra_autorizado': 'Tiempo extra autorizado',
    'extra_por_decidir': 'Tiempo extra por decidir',
  };

  /// Las que vienen en minutos y se muestran como horas.
  static const inMinutes = {
    'minutos_trabajados',
    'extra_autorizado',
    'extra_por_decidir',
  };

  final AccumulatedPeriod period;
  final DateTime from;
  final DateTime to;
  final Map<String, int> totals;

  int operator [](String key) => totals[key] ?? 0;

  factory Accumulated.fromJson(Map<String, dynamic> json) => Accumulated(
        period: AccumulatedPeriod.fromApi(json['periodo'] as String?),
        from: _date(json['desde']),
        to: _date(json['hasta']),
        totals: {
          for (final e in (json['totales'] as Map? ?? const {}).entries)
            '${e.key}': _int(e.value),
        },
      );
}
