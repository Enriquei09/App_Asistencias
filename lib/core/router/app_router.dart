import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/alerts/presentation/alert_detail_screen.dart';
import '../../features/alerts/presentation/alert_settings_screen.dart';
import '../../features/alerts/presentation/alerts_screen.dart';
import '../../features/attendance/domain/attendance_models.dart';
import '../../features/attendance/presentation/clarification_screen.dart';
import '../../features/attendance/presentation/dashboard_screen.dart';
import '../../features/attendance/presentation/punch_screen.dart';
import '../../features/attendance/presentation/schedule_screen.dart';
import '../../features/attendance/presentation/summary_screen.dart';
import '../../features/auth/application/auth_controller.dart';
import '../../features/auth/presentation/change_password_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/notices_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/requests/domain/leave_request.dart';
import '../../features/requests/presentation/new_request_screen.dart';
import '../../features/requests/presentation/requests_screen.dart';
import '../../shared/widgets/main_shell.dart';

abstract final class AppRoutes {
  static const splash = '/cargando';
  static const login = '/login';
  static const changePassword = '/contrasena';
  static const notices = '/avisos';
  static const home = '/inicio';
  static const schedule = '/horario';
  static const summary = '/resumen';
  static const requests = '/solicitudes';
  static const newRequest = '/solicitudes/nueva';
  static const alerts = '/alertas';
  static const alertSettings = '/alertas/configuracion';
  static const punch = '/checar';
  static const clarification = '/aclaracion';

  static String alertDetail(String id) => '/alertas/${Uri.encodeComponent(id)}';

  static String punchOf(PunchType type) => '$punch?tipo=${type.apiValue}';

  static String newRequestOf(RequestType type) =>
      '$newRequest?tipo=${type.name}';

  static String clarificationFor(int conformityId) =>
      '$clarification?conformidad=$conformityId';

  static String requestsOf(RequestType type) => '$requests?tipo=${type.name}';
}

final _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

RequestType? _parseType(String? name) =>
    RequestType.values.where((t) => t.name == name).firstOrNull;

/// A dónde debe estar el usuario según el estado de su sesión.
String? _gate(SessionStatus status) => switch (status) {
      SessionStatus.checking => AppRoutes.splash,
      SessionStatus.signedOut => AppRoutes.login,
      SessionStatus.passwordChange => AppRoutes.changePassword,
      SessionStatus.pendingNotices => AppRoutes.notices,
      SessionStatus.signedIn => null,
    };

const _gateRoutes = {
  AppRoutes.splash,
  AppRoutes.login,
  AppRoutes.changePassword,
  AppRoutes.notices,
};

final routerProvider = Provider<GoRouter>((ref) {
  final status = ValueNotifier<SessionStatus>(
    ref.read(authControllerProvider).status,
  );
  ref.listen(
    authControllerProvider,
    (_, next) => status.value = next.status,
  );
  ref.onDispose(status.dispose);

  final router = GoRouter(
    navigatorKey: _rootKey,
    initialLocation: AppRoutes.home,
    refreshListenable: status,
    redirect: (context, state) {
      final location = state.matchedLocation;
      final gate = _gate(status.value);
      if (gate != null) return location == gate ? null : gate;
      // Con sesión completa, las pantallas de acceso ya no aplican.
      return _gateRoutes.contains(location) ? AppRoutes.home : null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.changePassword,
        builder: (context, state) => const ChangePasswordScreen(),
      ),
      GoRoute(
        path: AppRoutes.notices,
        builder: (context, state) => const NoticesScreen(),
      ),
      GoRoute(
        path: AppRoutes.punch,
        builder: (context, state) {
          final tipo = state.uri.queryParameters['tipo'];
          return PunchScreen(
            initialType: tipo == null ? null : PunchType.fromApi(tipo),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.clarification,
        redirect: (context, state) =>
            int.tryParse(state.uri.queryParameters['conformidad'] ?? '') == null
                ? AppRoutes.summary
                : null,
        builder: (context, state) => ClarificationScreen(
          conformityId: int.parse(state.uri.queryParameters['conformidad']!),
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => MainShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: AppRoutes.home,
              builder: (context, state) => const DashboardScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: AppRoutes.schedule,
              builder: (context, state) => const ScheduleScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: AppRoutes.summary,
              builder: (context, state) => const SummaryScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: AppRoutes.requests,
              builder: (context, state) => RequestsScreen(
                initialType:
                    _parseType(state.uri.queryParameters['tipo']) ??
                        RequestType.vacation,
              ),
              routes: [
                GoRoute(
                  path: 'nueva',
                  parentNavigatorKey: _rootKey,
                  builder: (context, state) => NewRequestScreen(
                    initialType:
                        _parseType(state.uri.queryParameters['tipo']) ??
                            RequestType.vacation,
                  ),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: AppRoutes.alerts,
              builder: (context, state) => const AlertsScreen(),
              routes: [
                GoRoute(
                  path: 'configuracion',
                  builder: (context, state) => const AlertSettingsScreen(),
                ),
                GoRoute(
                  path: ':id',
                  builder: (context, state) =>
                      AlertDetailScreen(alertId: state.pathParameters['id']!),
                ),
              ],
            ),
          ]),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
