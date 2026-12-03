import 'package:app_asistencias/app.dart';
import 'package:app_asistencias/core/router/app_router.dart';
import 'package:app_asistencias/core/theme/app_colors.dart';
import 'package:app_asistencias/core/theme/neumorphism.dart';
import 'package:app_asistencias/features/alerts/application/alerts_providers.dart';
import 'package:app_asistencias/features/alerts/domain/alert_models.dart';
import 'package:app_asistencias/features/attendance/domain/attendance_models.dart';
import 'package:app_asistencias/features/attendance/domain/conformity.dart';
import 'package:app_asistencias/features/requests/domain/leave_request.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'support/fakes.dart';

/// Lunes 23 de noviembre de 2026, 08:55 (5 min antes de la entrada).
final _now = DateTime(2026, 11, 23, 8, 55);

/// Avanza el tiempo simulado para que terminen las operaciones asíncronas.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Conformity _pendingConformity() => Conformity(
      id: 4,
      status: ConformityStatus.pending,
      from: DateTime(2026, 11, 1),
      to: DateTime(2026, 11, 15),
      payGroup: 'Quincenal',
      punchCount: 20,
      totals: [
        for (final (c, n) in [
          ('asistencias', 10),
          ('faltas', 1),
          ('retardos', 1),
          ('minutos_retardo', 14),
        ])
          SummaryItem.fromJson({
            'concepto': c,
            'etiqueta': c,
            'cantidad': n,
            'en_minutos': c.startsWith('minutos'),
          }),
      ],
    );

void _phone(WidgetTester tester, {double width = 1170, double height = 2532}) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  setUpAll(() => initializeDateFormatting('es'));

  testWidgets(
      'login con contraseña temporal, avisos, checada y conformidad',
      (tester) async {
    _phone(tester);
    final auth = FakeAuthRepository(mustChangePassword: true, pendingNotices: 2);
    final api = FakeAttendanceRepository(now: _now)
      ..conformities.add(_pendingConformity());

    await tester.pumpWidget(ProviderScope(
      overrides: testOverrides(now: _now, auth: auth, attendance: api),
      child: const App(),
    ));
    await settle(tester);

    // Login con error y luego correcto.
    expect(find.text('Iniciar sesión'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), 'enrique@empresa.mx');
    await tester.enterText(find.byType(TextFormField).at(1), 'mala');
    await tester.tap(find.text('Entrar'));
    await settle(tester);
    expect(find.textContaining('credenciales'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(1), 'Temporal1');
    await tester.tap(find.text('Entrar'));
    await settle(tester);

    // Cambio de contraseña obligatorio.
    expect(find.text('Elige tu contraseña'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), 'Temporal1');
    await tester.enterText(find.byType(TextFormField).at(1), 'NuevaClave2026');
    await tester.enterText(find.byType(TextFormField).at(2), 'NuevaClave2026');
    await tester.tap(find.text('Guardar contraseña'));
    await settle(tester);

    // Aviso de privacidad y acuerdo.
    expect(find.text('Avisos y acuerdos'), findsOneWidget);
    await tester.tap(find.text('He leído y acepto').first);
    await settle(tester);
    await tester.tap(find.text('He leído y acepto').first);
    await settle(tester);
    expect(auth.accepted, {1, 2});

    // Inicio con datos de /yo y /horario.
    expect(find.text('Enrique Rubio Pérez'), findsOneWidget);
    expect(find.text('Turno: 09:00 – 18:00'), findsOneWidget);
    expect(find.text('Entrada pendiente'), findsOneWidget);

    // Registrar entrada con ubicación.
    await tester.tap(find.text('Registrar entrada'));
    await settle(tester);
    expect(find.text('Ubicación detectada'), findsOneWidget);
    await tester.tap(find.widgetWithText(NeuFilledButton, 'Registrar entrada'));
    await settle(tester);

    expect(api.sent.single.single.type, PunchType.entry);
    expect(api.sent.single.single.latitude, 19.4326);
    expect(find.text('En jornada'), findsOneWidget);

    // Conformidad pendiente.
    await tester.tap(find.text('Resumen').last);
    await settle(tester);
    // El aviso "Entrada registrada" sigue visible y tapa el botón: se descarta.
    ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first))
        .hideCurrentSnackBar();
    await settle(tester);
    expect(find.textContaining('Pendiente'), findsWidgets);
    await tester.ensureVisible(find.text('Estoy conforme'));
    await tester.tap(find.text('Estoy conforme'));
    await settle(tester);
    await tester.tap(find.widgetWithText(NeuFilledButton, 'Estoy conforme').last);
    await settle(tester);
    expect(api.answers.single, (4, true, null));
  });

  testWidgets('sin conexión la checada queda en cola', (tester) async {
    _phone(tester);
    final auth = FakeAuthRepository()..hasToken = true;
    final api = FakeAttendanceRepository(now: _now);

    await tester.pumpWidget(ProviderScope(
      overrides: testOverrides(now: _now, auth: auth, attendance: api),
      child: const App(),
    ));
    await settle(tester);
    expect(find.text('Entrada pendiente'), findsOneWidget);

    api.offline = true;
    await tester.tap(find.text('Registrar entrada'));
    await settle(tester);
    await tester.tap(find.widgetWithText(NeuFilledButton, 'Registrar entrada'));
    await settle(tester);

    expect(find.text('Pendiente de envío'), findsOneWidget);
    expect(api.punches, isEmpty);
  });

  testWidgets('todas las pantallas se renderizan sin errores', (tester) async {
    // Teléfono angosto (360 dp) para detectar desbordes.
    _phone(tester, width: 1080, height: 2340);
    final auth = FakeAuthRepository()..hasToken = true;
    final api = FakeAttendanceRepository(now: _now)
      ..conformities.add(_pendingConformity())
      ..punches.add(Punch(
        id: 1,
        type: PunchType.entry,
        registeredAt: DateTime.utc(2026, 11, 19, 15, 14),
        localTime: DateTime(2026, 11, 19, 9, 14),
        source: 'app',
        review: PunchReview.pending,
      ));

    await tester.pumpWidget(ProviderScope(
      overrides: testOverrides(now: _now, auth: auth, attendance: api),
      child: const App(),
    ));
    await settle(tester);

    final container = ProviderScope.containerOf(tester.element(find.byType(App)));
    final router = container.read(routerProvider);
    final alerts = container.read(alertsProvider).value!;
    expect(alerts.map((a) => a.type), containsAll([
      AlertType.lateEntry,
      AlertType.incident,
      AlertType.punchReview,
      AlertType.conformity,
    ]));

    final locations = [
      AppRoutes.home,
      AppRoutes.schedule,
      AppRoutes.summary,
      AppRoutes.requests,
      AppRoutes.newRequestOf(RequestType.vacation),
      AppRoutes.newRequestOf(RequestType.emergency),
      AppRoutes.alerts,
      AppRoutes.alertSettings,
      for (final a in alerts) AppRoutes.alertDetail(a.id),
      AppRoutes.punch,
      AppRoutes.clarificationFor(4),
    ];

    for (final location in locations) {
      router.go(location);
      await settle(tester);
      expect(tester.takeException(), isNull, reason: location);
    }

    router.go(AppRoutes.schedule);
    await settle(tester);
    for (final view in ['Día', 'Semana', 'Mes']) {
      await tester.tap(find.text(view));
      await settle(tester);
      expect(tester.takeException(), isNull, reason: 'Horario $view');
    }

    // Periodo en curso (estimado) del resumen.
    router.go(AppRoutes.summary);
    await settle(tester);
    await tester.tap(find.byType(DropdownButtonFormField<int?>));
    await settle(tester);
    await tester.tap(find.text('Mes en curso (estimado)').last);
    await settle(tester);
    expect(tester.takeException(), isNull, reason: 'Resumen estimado');
    expect(find.text('Detalle de incidencias'), findsOneWidget);

    // El sistema pasa a modo oscuro con la app abierta: cambia la paleta y
    // todas las pantallas siguen renderizando.
    expect(AppColors.isDark, isFalse);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await settle(tester);
    expect(AppColors.isDark, isTrue);
    expect(AppColors.background, AppPalette.dark.background);
    for (final location in locations) {
      router.go(location);
      await settle(tester);
      expect(tester.takeException(), isNull, reason: 'oscuro: $location');
    }

    // ...y vuelve a modo claro.
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await settle(tester);
    expect(AppColors.isDark, isFalse);
  });

  testWidgets('arranca directo en modo oscuro si el sistema lo tiene',
      (tester) async {
    _phone(tester);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final auth = FakeAuthRepository();
    final api = FakeAttendanceRepository(now: _now);

    await tester.pumpWidget(ProviderScope(
      overrides: testOverrides(now: _now, auth: auth, attendance: api),
      child: const App(),
    ));
    await settle(tester);

    expect(find.text('Iniciar sesión'), findsOneWidget);
    expect(AppColors.isDark, isTrue);
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor ??
          Theme.of(tester.element(find.byType(Scaffold).first))
              .scaffoldBackgroundColor,
      AppPalette.dark.background,
    );
    expect(tester.takeException(), isNull);
  });
}
