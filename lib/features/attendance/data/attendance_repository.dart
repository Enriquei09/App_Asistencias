import 'package:dio/dio.dart';

import '../../../core/api/api_client.dart';
import '../domain/attendance_models.dart';
import '../domain/conformity.dart';

abstract interface class AttendanceRepository {
  /// `GET /horario` (máximo 62 días por consulta).
  Future<List<ScheduleDay>> fetchSchedule(DateTime from, DateTime to);

  /// `GET /checadas` (máximo 93 días por consulta).
  Future<List<Punch>> fetchPunches(DateTime from, DateTime to);

  /// `GET /calendario` (máximo 42 días por consulta).
  Future<AttendanceCalendar> fetchCalendar(DateTime from, DateTime to);

  /// `GET /acumulado` del periodo que contiene [date] (sin fecha, hoy en la
  /// zona del centro de trabajo).
  Future<Accumulated> fetchAccumulated(
    AccumulatedPeriod period, {
    DateTime? date,
  });

  /// `POST /checadas` en lote. Devuelve un resultado por checada, en el mismo orden.
  Future<List<PunchResult>> sendPunches(List<PendingPunch> punches);

  Future<List<Conformity>> fetchConformities();

  /// `POST /conformidades/{id}/responder`.
  Future<ConformityStatus> answerConformity(
    int id, {
    required bool agree,
    String? reason,
  });
}

class ApiAttendanceRepository implements AttendanceRepository {
  ApiAttendanceRepository(this._api);

  final ApiClient _api;

  /// Límite del backend por lote.
  static const maxBatch = 200;

  static String _ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Future<List<ScheduleDay>> fetchSchedule(DateTime from, DateTime to) async {
    final json = await _api.get(
      '/horario',
      query: {'desde': _ymd(from), 'hasta': _ymd(to)},
    );
    return [
      for (final d in (json['dias'] as List? ?? const []))
        ScheduleDay.fromJson(Map<String, dynamic>.from(d as Map)),
    ];
  }

  @override
  Future<List<Punch>> fetchPunches(DateTime from, DateTime to) async {
    final json = await _api.get(
      '/checadas',
      query: {'desde': _ymd(from), 'hasta': _ymd(to)},
    );
    return [
      for (final c in (json['checadas'] as List? ?? const []))
        Punch.fromJson(Map<String, dynamic>.from(c as Map)),
    ];
  }

  @override
  Future<AttendanceCalendar> fetchCalendar(DateTime from, DateTime to) async {
    final json = await _api.get(
      '/calendario',
      query: {'desde': _ymd(from), 'hasta': _ymd(to)},
    );
    return AttendanceCalendar.fromJson(json);
  }

  @override
  Future<Accumulated> fetchAccumulated(
    AccumulatedPeriod period, {
    DateTime? date,
  }) async {
    final json = await _api.get(
      '/acumulado',
      query: {
        'periodo': period.apiValue,
        if (date != null) 'fecha': _ymd(date),
      },
    );
    return Accumulated.fromJson(json);
  }

  @override
  Future<List<PunchResult>> sendPunches(List<PendingPunch> punches) async {
    assert(punches.length <= maxBatch);
    final hasPhotos = punches.any((p) => p.photoPath != null);

    // Con foto se manda multipart (`checadas[N][foto]`); sin foto, JSON.
    final Object body;
    if (hasPhotos) {
      final form = FormData();
      for (final (i, p) in punches.indexed) {
        _addFields(form, 'checadas[$i]', p.toApiFields());
        if (p.photoPath != null) {
          form.files.add(MapEntry(
            'checadas[$i][foto]',
            await MultipartFile.fromFile(p.photoPath!, filename: 'checada.jpg'),
          ));
        }
      }
      body = form;
    } else {
      body = {'checadas': [for (final p in punches) p.toApiFields()]};
    }

    final json = await _api.postAllowing422('/checadas', data: body);
    return [
      for (final r in (json['resultados'] as List? ?? const []))
        PunchResult.fromJson(Map<String, dynamic>.from(r as Map)),
    ];
  }

  /// Aplana un mapa a campos de formulario: `checadas[0][senales][x]=1`.
  static void _addFields(FormData form, String prefix, Map<String, Object> m) {
    for (final e in m.entries) {
      final key = '$prefix[${e.key}]';
      final value = e.value;
      if (value is Map) {
        _addFields(form, key, Map<String, Object>.from(value));
      } else if (value is bool) {
        form.fields.add(MapEntry(key, value ? '1' : '0'));
      } else {
        form.fields.add(MapEntry(key, '$value'));
      }
    }
  }

  @override
  Future<List<Conformity>> fetchConformities() async {
    final json = await _api.get('/conformidades');
    return [
      for (final c in (json['conformidades'] as List? ?? const []))
        Conformity.fromJson(Map<String, dynamic>.from(c as Map)),
    ];
  }

  @override
  Future<ConformityStatus> answerConformity(
    int id, {
    required bool agree,
    String? reason,
  }) async {
    final json = await _api.post('/conformidades/$id/responder', data: {
      'decision': agree
          ? ConformityStatus.agreed.apiValue
          : ConformityStatus.rejected.apiValue,
      'motivo': ?reason,
    });
    return ConformityStatus.fromApi(json['estado'] as String?);
  }
}
