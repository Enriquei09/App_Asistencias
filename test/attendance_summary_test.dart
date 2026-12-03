import 'package:app_asistencias/features/attendance/application/attendance_providers.dart';
import 'package:app_asistencias/features/attendance/domain/attendance_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

ScheduleDay _shift(DateTime date) => ScheduleDay(
      date: date,
      assigned: true,
      workday: true,
      start: const TimeOfDay(hour: 9, minute: 0),
      end: const TimeOfDay(hour: 18, minute: 0),
      toleranceMinutes: 10,
    );

Punch _punch(int id, PunchType type, DateTime at, {PunchReview? review}) =>
    Punch(
      id: id,
      type: type,
      registeredAt: at.toUtc(),
      localTime: at,
      source: 'app',
      review: review,
    );

void main() {
  final now = DateTime(2026, 11, 23, 12);

  group('estado estimado del día', () {
    test('entrada dentro de la tolerancia es asistencia', () {
      final d = AttendanceDay.derive(
        schedule: _shift(DateTime(2026, 11, 20)),
        punches: [_punch(1, PunchType.entry, DateTime(2026, 11, 20, 9, 10))],
        now: now,
      );
      expect(d.status, DayStatus.attendance);
    });

    test('entrada después de la tolerancia es retardo con minutos', () {
      final d = AttendanceDay.derive(
        schedule: _shift(DateTime(2026, 11, 19)),
        punches: [
          _punch(1, PunchType.entry, DateTime(2026, 11, 19, 9, 14)),
          _punch(2, PunchType.exit, DateTime(2026, 11, 19, 18, 5)),
        ],
        now: now,
      );
      expect(d.status, DayStatus.late);
      expect(d.lateMinutes, 14);
      expect(d.exit!.id, 2);
    });

    test('día laborable pasado sin checadas es falta; hoy, pendiente', () {
      final past = AttendanceDay.derive(
        schedule: _shift(DateTime(2026, 11, 11)),
        punches: const [],
        now: now,
      );
      final today = AttendanceDay.derive(
        schedule: _shift(DateTime(2026, 11, 23)),
        punches: const [],
        now: now,
      );
      expect(past.status, DayStatus.absence);
      expect(today.status, DayStatus.pending);
    });

    test('una checada rechazada en revisión no cuenta', () {
      final d = AttendanceDay.derive(
        schedule: _shift(DateTime(2026, 11, 18)),
        punches: [
          _punch(1, PunchType.entry, DateTime(2026, 11, 18, 9),
              review: PunchReview.rejected),
        ],
        now: now,
      );
      expect(d.status, DayStatus.absence);
    });

    test('checadas sin tipo: la primera es entrada y la última salida', () {
      final d = AttendanceDay.derive(
        schedule: _shift(DateTime(2026, 11, 17)),
        punches: [
          _punch(1, PunchType.untyped, DateTime(2026, 11, 17, 8, 55)),
          _punch(2, PunchType.untyped, DateTime(2026, 11, 17, 18, 2)),
        ],
        now: now,
      );
      expect(d.entry!.id, 1);
      expect(d.exit!.id, 2);
    });

    test('descanso y sin horario', () {
      final rest = AttendanceDay.derive(
        schedule: ScheduleDay(date: DateTime(2026, 11, 22), assigned: true),
        punches: const [],
        now: now,
      );
      final none = AttendanceDay.derive(
        schedule: ScheduleDay(date: DateTime(2026, 11, 21), assigned: false),
        punches: const [],
        now: now,
      );
      expect(rest.status, DayStatus.rest);
      expect(none.status, DayStatus.unassigned);
    });
  });

  group('cola de checadas', () {
    late FakeAttendanceRepository api;
    late MemoryPunchQueueStore store;
    late ProviderContainer container;

    setUp(() {
      api = FakeAttendanceRepository(now: now);
      store = MemoryPunchQueueStore();
      container = ProviderContainer(overrides: testOverrides(
        now: now,
        auth: FakeAuthRepository(),
        attendance: api,
        queue: store,
      ));
      addTearDown(container.dispose);
    });

    PunchController controller() =>
        container.read(punchControllerProvider.notifier);

    test('con conexión se envía y no queda en la cola', () async {
      final r = await controller().register(type: PunchType.entry, uuid: 'a');
      expect(r.kind, PunchOutcomeKind.sent);
      expect(api.punches, hasLength(1));
      expect(store.saved, isEmpty);
    });

    test('sin conexión se guarda y se envía después con el mismo uuid', () async {
      api.offline = true;
      final r = await controller().register(type: PunchType.entry, uuid: 'b');
      expect(r.kind, PunchOutcomeKind.queued);
      expect(store.saved.single.uuid, 'b');

      api.offline = false;
      await controller().flush();
      expect(store.saved, isEmpty);
      expect(api.sent.last.single.uuid, 'b');
    });

    test('la cola sobrevive a reiniciar la app', () async {
      api.offline = true;
      await controller().register(type: PunchType.entry, uuid: 'c');

      // "Reinicio": un contenedor nuevo con el mismo almacenamiento.
      api.offline = false;
      final restarted = ProviderContainer(overrides: testOverrides(
        now: now,
        auth: FakeAuthRepository(),
        attendance: api,
        queue: store,
      ));
      addTearDown(restarted.dispose);
      restarted.read(punchControllerProvider);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(api.punches.single.type, PunchType.entry);
      expect(store.saved, isEmpty);
    });

    test('un rechazo se informa y sale de la cola', () async {
      api.rejectWith = 'foto_requerida';
      final r = await controller().register(type: PunchType.entry, uuid: 'd');
      expect(r.kind, PunchOutcomeKind.rejected);
      expect(r.message, contains('foto'));
      expect(store.saved, isEmpty);
    });
  });
}
