import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../data/auth_repository.dart';
import '../domain/profile.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => ApiAuthRepository(
    ref.watch(apiClientProvider),
    ref.watch(tokenStorageProvider),
  ),
);

enum SessionStatus {
  /// Revisando si hay un token guardado.
  checking,
  signedOut,

  /// Contraseña temporal: solo puede cambiarla o salir.
  passwordChange,

  /// Debe aceptar el aviso de privacidad / acuerdo vigentes.
  pendingNotices,
  signedIn,
}

class AuthState {
  const AuthState({
    required this.status,
    this.profile,
    this.isLoading = false,
    this.error,
    this.offline = false,
  });

  final SessionStatus status;
  final Profile? profile;
  final bool isLoading;
  final String? error;

  /// La sesión se abrió con el perfil guardado porque no hubo conexión.
  final bool offline;

  bool get isAuthenticated => status == SessionStatus.signedIn;

  AuthState copyWith({bool? isLoading, String? error}) => AuthState(
        status: status,
        profile: profile,
        isLoading: isLoading ?? this.isLoading,
        error: error,
        offline: offline,
      );
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

class AuthController extends Notifier<AuthState> {
  AuthRepository get _repo => ref.read(authRepositoryProvider);

  @override
  AuthState build() {
    final events = ref.watch(sessionEventsProvider);
    events.onUnauthorized = _onUnauthorized;
    events.onBlocked = _onBlocked;
    Future.microtask(_restore);
    return const AuthState(status: SessionStatus.checking);
  }

  Future<void> _restore() async {
    if (!await _repo.hasSession()) {
      state = const AuthState(status: SessionStatus.signedOut);
      return;
    }
    await _loadProfile(allowOffline: true);
  }

  Future<void> signIn(String email, String password) async {
    state = state.copyWith(isLoading: true);
    try {
      final mustChange = await _repo.signIn(email: email, password: password);
      if (mustChange) {
        state = const AuthState(status: SessionStatus.passwordChange);
      } else {
        await _loadProfile();
      }
    } on ApiException catch (e) {
      state = AuthState(status: SessionStatus.signedOut, error: e.message);
    }
  }

  Future<void> changePassword({
    required String current,
    required String password,
    required String confirmation,
  }) async {
    // Los errores de validación los muestra el formulario.
    await _repo.changePassword(
      current: current,
      password: password,
      confirmation: confirmation,
    );
    await _loadProfile();
  }

  /// Después de aceptar los avisos, se vuelve a pedir el perfil.
  Future<void> refreshProfile() => _loadProfile(allowOffline: true);

  Future<void> signOut() async {
    state = state.copyWith(isLoading: true);
    await _repo.signOut();
    state = const AuthState(status: SessionStatus.signedOut);
  }

  Future<void> _loadProfile({bool allowOffline = false}) async {
    try {
      final profile = await _repo.fetchProfile();
      state = AuthState(
        status: profile.pendingNotices > 0
            ? SessionStatus.pendingNotices
            : SessionStatus.signedIn,
        profile: profile,
      );
    } on ApiException catch (e) {
      if (e.code == 'cambio_contrasena') {
        state = const AuthState(status: SessionStatus.passwordChange);
      } else if (e.isNetwork && allowOffline) {
        final cached = await _repo.cachedProfile();
        state = cached == null
            ? AuthState(status: SessionStatus.signedOut, error: e.message)
            : AuthState(
                status: SessionStatus.signedIn,
                profile: cached,
                offline: true,
              );
      } else if (e.isUnauthorized) {
        // Ya lo maneja _onUnauthorized.
      } else {
        state = AuthState(status: SessionStatus.signedOut, error: e.message);
      }
    }
  }

  void _onUnauthorized() {
    if (state.status == SessionStatus.signedOut) return;
    _repo.signOut();
    state = const AuthState(
      status: SessionStatus.signedOut,
      error: 'Tu sesión expiró. Inicia sesión de nuevo.',
    );
  }

  void _onBlocked(String code) {
    switch (code) {
      case 'cambio_contrasena':
        state = AuthState(
          status: SessionStatus.passwordChange,
          profile: state.profile,
        );
      case 'aceptacion_pendiente':
        state = AuthState(
          status: SessionStatus.pendingNotices,
          profile: state.profile,
        );
    }
  }
}
