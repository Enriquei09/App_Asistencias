import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:app_asistencias/core/api/api_client.dart';
import 'package:app_asistencias/core/api/api_exception.dart';
import 'package:app_asistencias/core/api/token_storage.dart';
import 'package:app_asistencias/features/attendance/data/attendance_repository.dart';
import 'package:app_asistencias/features/attendance/domain/attendance_models.dart';
import 'package:app_asistencias/features/attendance/domain/conformity.dart';
import 'package:app_asistencias/features/auth/data/auth_repository.dart';
import 'package:app_asistencias/features/auth/domain/profile.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

/// Responde peticiones de Dio sin red y guarda la última.
class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final (int, Object) Function(RequestOptions) handler;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final (status, body) = handler(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

({ApiClient api, _FakeAdapter adapter, SessionEvents events}) _client(
  (int, Object) Function(RequestOptions) handler,
) {
  final adapter = _FakeAdapter(handler);
  final dio = Dio(BaseOptions(baseUrl: 'http://api.test/api/v1'))
    ..httpClientAdapter = adapter;
  final events = SessionEvents();
  return (
    api: ApiClient(tokens: TokenStorage(), events: events, dio: dio),
    adapter: adapter,
    events: events,
  );
}

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({'api_token': 'tok-123'});
    SharedPreferences.setMockInitialValues({});
  });

  group('respuestas del backend', () {
    test('GET /yo', () {
      final p = Profile.fromJson(yoJson(exigeFoto: true));
      expect(p.displayName, 'Enrique Rubio Pérez');
      expect(p.initials, 'ER');
      expect(p.employee!.employeeNumber, '000123');
      expect(p.policy!.requiresPhoto, isTrue);
      expect(p.policy!.requiresGeofence, isTrue);
      expect(p.policy!.identificationMethods, ['app_personal']);
      expect(p.policy!.offlineWindowHours, 72);
    });

    test('GET /yo sin relación laboral ni política', () {
      final p = Profile.fromJson({
        'usuario': {'id': 1, 'nombre': 'Ana', 'email': 'ana@x.mx'},
        'empleado': null,
        'avisos_pendientes': 0,
        'politica': null,
      });
      expect(p.employee, isNull);
      expect(p.policy, isNull);
      expect(p.displayName, 'Ana');
    });

    test('GET /horario', () {
      final laborable = ScheduleDay.fromJson({
        'fecha': '2026-11-23',
        'asignado': true,
        'laborable': true,
        'entrada': '22:00',
        'salida': '06:00',
        'cruza_medianoche': true,
        'zona_horaria': 'America/Mexico_City',
        'zona_flotante': false,
        'comision': 'Planta Sur',
        'tolerancia_minutos': 10,
        'comida_minutos': 30,
        'horario': 'Nocturno',
      });
      expect(laborable.isWorkday, isTrue);
      expect(laborable.startAt, DateTime(2026, 11, 23, 22));
      expect(laborable.endAt, DateTime(2026, 11, 24, 6));
      expect(laborable.toleranceLimit, DateTime(2026, 11, 23, 22, 10));
      expect(laborable.commission, 'Planta Sur');

      final sinHorario =
          ScheduleDay.fromJson({'fecha': '2026-11-22', 'asignado': false});
      expect(sinHorario.assigned, isFalse);
      expect(sinHorario.isWorkday, isFalse);
    });

    test('GET /checadas', () {
      final p = Punch.fromJson({
        'id': 10,
        'tipo': 'entrada',
        'registrada_en': '2026-11-23T15:02:10+00:00',
        'hora_local': '2026-11-23 09:02:10',
        'zona_horaria': 'America/Mexico_City',
        'fuente': 'app',
        'dispositivo': null,
        'hora_confiable': true,
        'revision': 'pendiente',
      });
      expect(p.type, PunchType.entry);
      expect(p.localTime, DateTime(2026, 11, 23, 9, 2, 10));
      expect(p.review, PunchReview.pending);
      expect(p.counts, isTrue);
    });

    test('GET /conformidades', () {
      final c = Conformity.fromJson({
        'id': 4,
        'estado': 'pendiente',
        'periodo': {'desde': '2026-11-01', 'hasta': '2026-11-15', 'grupo': 'Quincenal'},
        'checadas': 22,
        'resumen': {
          'totales': [
            {'concepto': 'asistencias', 'etiqueta': 'Asistencias', 'cantidad': 10, 'en_minutos': false},
            {'concepto': 'minutos_retardo', 'etiqueta': 'Minutos de retardo', 'cantidad': 14, 'en_minutos': true},
            {'concepto': 'minutos_extra_dobles', 'etiqueta': 'Tiempo extra doble (minutos)', 'cantidad': 200, 'en_minutos': true},
          ],
          'ajustes': [],
          'sello': 'abc',
        },
        'motivo': null,
        'respondida_en': null,
      });
      expect(c.isPending, isTrue);
      expect(c.quantityOf('asistencias'), 10);
      expect(c.quantityOf('faltas'), 0);
      expect(c.totals!.last.inMinutes, isTrue);
    });
  });

  group('peticiones a la API', () {
    test('login manda email, password y dispositivo y guarda el token', () async {
      final c = _client((_) => (200, {'token': 'nuevo', 'debe_cambiar_contrasena': true}));
      final repo = ApiAuthRepository(c.api, TokenStorage());

      final mustChange = await repo.signIn(email: ' a@b.mx ', password: 'x');

      expect(mustChange, isTrue);
      final req = c.adapter.requests.single;
      expect(req.path, '/login');
      expect(req.data['email'], 'a@b.mx');
      expect(req.data['dispositivo'], startsWith('app-'));
      expect(await TokenStorage().readToken(), 'nuevo');
    });

    test('las peticiones llevan el token Bearer', () async {
      final c = _client((_) => (200, yoJson()));
      await ApiAuthRepository(c.api, TokenStorage()).fetchProfile();
      expect(c.adapter.requests.single.headers['Authorization'], 'Bearer tok-123');
    });

    test('checadas sin foto van como JSON con todos los campos', () async {
      final c = _client((_) => (200, {
            'resultados': [
              {'uuid': 'u1', 'estado': 'registrada', 'checada_id': 9},
            ],
          }));
      final repo = ApiAttendanceRepository(c.api);

      final results = await repo.sendPunches([
        PendingPunch(
          uuid: 'u1',
          type: PunchType.entry,
          deviceTime: DateTime.utc(2026, 11, 23, 15),
          latitude: 19.43,
          longitude: -99.13,
          accuracyMeters: 8,
          signals: const {'ubicacion_simulada': true},
        ),
      ]);

      expect(results.single.isAccepted, isTrue);
      final body = c.adapter.requests.single.data as Map;
      final item = (body['checadas'] as List).single as Map;
      expect(item, {
        'uuid': 'u1',
        'tipo': 'entrada',
        'hora_dispositivo': '2026-11-23T15:00:00.000Z',
        'forma_identificacion': 'app_personal',
        'latitud': 19.43,
        'longitud': -99.13,
        'precision_metros': 8,
        'senales': {'ubicacion_simulada': true},
      });
    });

    test('checadas con foto van como multipart checadas[N][foto]', () async {
      final dir = Directory.systemTemp.createTempSync('checada_test');
      final photo = File('${dir.path}/foto.jpg')
        ..writeAsBytesSync([0xFF, 0xD8, 0xFF]);
      addTearDown(() {
        // En Windows el archivo puede seguir abierto por el stream de Dio.
        try {
          dir.deleteSync(recursive: true);
        } on FileSystemException {
          // Es un temporal; el sistema lo limpia.
        }
      });

      final c = _client((_) => (200, {'resultados': []}));
      await ApiAttendanceRepository(c.api).sendPunches([
        PendingPunch(
          uuid: 'u2',
          type: PunchType.exit,
          deviceTime: DateTime.utc(2026, 11, 23, 24),
          photoPath: photo.path,
        ),
      ]);

      final form = c.adapter.requests.single.data as FormData;
      final fields = Map.fromEntries(form.fields);
      expect(fields['checadas[0][tipo]'], 'salida');
      expect(fields['checadas[0][uuid]'], 'u2');
      expect(form.files.single.key, 'checadas[0][foto]');
    });

    test('un 422 con resultados no es excepción: trae los rechazos', () async {
      final c = _client((_) => (422, {
            'resultados': [
              {'uuid': 'u3', 'estado': 'rechazada', 'motivo': 'foto_requerida'},
            ],
          }));
      final results = await ApiAttendanceRepository(c.api).sendPunches([
        PendingPunch(uuid: 'u3', type: PunchType.entry, deviceTime: DateTime(2026)),
      ]);
      expect(results.single.isRejected, isTrue);
      expect(results.single.reasonLabel, contains('foto'));
    });

    test('errores de validación de Laravel se traducen', () async {
      final c = _client((_) => (422, {
            'message': 'The email field is required.',
            'errors': {
              'email': ['Estas credenciales no coinciden con nuestros registros.'],
            },
          }));
      await expectLater(
        ApiAuthRepository(c.api, TokenStorage()).signIn(email: 'a@b.mx', password: 'x'),
        throwsA(isA<ApiException>()
            .having((e) => e.message, 'message', contains('credenciales'))
            .having((e) => e.fieldError('email'), 'email', isNotNull)),
      );
    });

    test('403 con código avisa a la sesión', () async {
      final c = _client((_) => (403, {
            'message': 'Debes aceptar el aviso…',
            'codigo': 'aceptacion_pendiente',
          }));
      String? blocked;
      c.events.onBlocked = (code) => blocked = code;

      await expectLater(
        ApiAttendanceRepository(c.api).fetchConformities(),
        throwsA(isA<ApiException>()),
      );
      expect(blocked, 'aceptacion_pendiente');
    });

    test('responder conformidad manda decision y motivo', () async {
      final c = _client((_) => (200, {'estado': 'rechazada', 'respondida_en': null}));
      final status = await ApiAttendanceRepository(c.api)
          .answerConformity(4, agree: false, reason: 'Falta el día 11');
      expect(status, ConformityStatus.rejected);
      final req = c.adapter.requests.single;
      expect(req.path, '/conformidades/4/responder');
      expect(req.data, {'decision': 'rechazada', 'motivo': 'Falta el día 11'});
    });

    test('horario y checadas piden el rango con formato Y-m-d', () async {
      final c = _client((o) => (200, o.path == '/horario' ? {'dias': []} : {'checadas': []}));
      final repo = ApiAttendanceRepository(c.api);
      await repo.fetchSchedule(DateTime(2026, 11, 1), DateTime(2026, 11, 30));
      expect(
        c.adapter.requests.single.queryParameters,
        {'desde': '2026-11-01', 'hasta': '2026-11-30'},
      );
    });

    // Respuesta tal como la arma MiCalendarioController.
    test('GET /calendario', () async {
      final c = _client((_) => (200, {
            'desde': '2026-11-01',
            'hasta': '2026-11-30',
            'festivos': [
              {
                'fecha': '2026-11-16',
                'nombre': 'Revolución Mexicana',
                'tipo': 'oficial',
                'tipo_etiqueta': 'Oficial',
              },
            ],
            'ausencias': [
              {
                'id': 9,
                'tipo_clave': 'vacaciones',
                'tipo_nombre': 'Vacaciones',
                'tono': 'cielo',
                'desde': '2026-11-09',
                'hasta': '2026-11-11',
                'dias': 3,
              },
            ],
            'faltas': [
              {
                'fecha': '2026-11-18',
                'estado': 'falta',
                'estado_etiqueta': 'Falta',
                'marca': 'incidencia',
                'zona_horaria': 'America/Mexico_City',
                'horario': '09:00 – 18:00',
                'entrada': null,
                'salida': null,
                'minutos_retardo': 0,
                'minutos_salida_anticipada': 0,
                'minutos_trabajados': 0,
                'minutos_extra_autorizados': 0,
                'es_festivo': false,
                'incidencias': [],
                'justificadas': [],
                'por_justificar': ['falta'],
              },
            ],
            'asistencias': [
              {
                'fecha': '2026-11-19',
                'estado': 'asistencia',
                'estado_etiqueta': 'Asistencia',
                'marca': 'incidencia',
                'zona_horaria': 'America/Mexico_City',
                'horario': '09:00 – 18:00',
                'entrada': '09:14',
                'salida': '18:02',
                'minutos_retardo': 14,
                'minutos_salida_anticipada': 0,
                'minutos_trabajados': 528,
                'minutos_extra_autorizados': 0,
                'es_festivo': false,
                'incidencias': [
                  {'valor': 'retardo', 'etiqueta': 'Retardo'},
                ],
                'justificadas': [],
                'por_justificar': ['retardo'],
              },
            ],
          }));
      final cal = await ApiAttendanceRepository(c.api)
          .fetchCalendar(DateTime(2026, 11, 1), DateTime(2026, 11, 30));

      final req = c.adapter.requests.single;
      expect(req.path, '/calendario');
      expect(req.queryParameters, {'desde': '2026-11-01', 'hasta': '2026-11-30'});

      expect(cal.holidayOn(DateTime(2026, 11, 16))?.name, 'Revolución Mexicana');
      final vac = cal.absenceOn(DateTime(2026, 11, 10))!;
      expect(vac.typeName, 'Vacaciones');
      expect(vac.color, toneColors['cielo']);
      expect(cal.absenceOn(DateTime(2026, 11, 12)), isNull);

      final falta = cal.dayOn(DateTime(2026, 11, 18))!;
      expect(falta.isAbsence, isTrue);
      expect(falta.toJustify, ['falta']);

      final late = cal.dayOn(DateTime(2026, 11, 19))!;
      expect(late.isLate, isTrue);
      expect(late.entry, '09:14');
      expect(late.workedMinutes, 528);
      expect(late.incidents.single.label, 'Retardo');
    });

    // Respuesta tal como la arma MiAcumuladoController.
    test('GET /acumulado', () async {
      final c = _client((_) => (200, {
            'periodo': 'quincena',
            'desde': '2026-11-16',
            'hasta': '2026-11-30',
            'totales': {
              'dias': 6,
              'a_tiempo': 4,
              'retardos': 1,
              'minutos_retardo': 14,
              'faltas': 1,
              'faltas_sin_justificar': 1,
              'omisiones': 0,
              'salidas_anticipadas': 0,
              'salidas_despues': 2,
              'minutos_trabajados': 2640,
              'extra_autorizado': 30,
              'extra_por_decidir': 0,
            },
          }));
      final repo = ApiAttendanceRepository(c.api);
      final a = await repo.fetchAccumulated(
        AccumulatedPeriod.fortnight,
        date: DateTime(2026, 11, 23),
      );
      expect(c.adapter.requests.single.path, '/acumulado');
      expect(c.adapter.requests.single.queryParameters,
          {'periodo': 'quincena', 'fecha': '2026-11-23'});
      expect(a.period, AccumulatedPeriod.fortnight);
      expect(a.from, DateTime(2026, 11, 16));
      expect(a['minutos_trabajados'], 2640);
      expect(a['no_existe'], 0);

      // Sin fecha no se manda `fecha`: el backend usa hoy en la zona del centro.
      await repo.fetchAccumulated(AccumulatedPeriod.year);
      expect(c.adapter.requests.last.queryParameters, {'periodo': 'anio'});
    });
  });
}
