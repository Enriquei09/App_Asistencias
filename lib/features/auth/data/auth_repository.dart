import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/token_storage.dart';
import '../domain/legal_document.dart';
import '../domain/profile.dart';

abstract interface class AuthRepository {
  Future<bool> hasSession();

  /// Devuelve `true` si el backend exige cambiar la contraseña (temporal).
  Future<bool> signIn({required String email, required String password});
  Future<void> signOut();

  Future<Profile> fetchProfile();

  /// Último perfil recibido, para abrir la app sin conexión.
  Future<Profile?> cachedProfile();

  Future<void> changePassword({
    required String current,
    required String password,
    required String confirmation,
  });

  Future<List<LegalDocument>> fetchNotices();
  Future<void> acceptNotice(int versionId);
}

class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository(this._api, this._tokens);

  final ApiClient _api;
  final TokenStorage _tokens;

  static const _profileKey = 'perfil_yo';

  @override
  Future<bool> hasSession() async => await _tokens.readToken() != null;

  @override
  Future<bool> signIn({required String email, required String password}) async {
    final json = await _api.post('/login', data: {
      'email': email.trim(),
      'password': password,
      'dispositivo': await _tokens.deviceId(),
    });
    await _tokens.saveToken(json['token'] as String);
    return json['debe_cambiar_contrasena'] == true;
  }

  @override
  Future<void> signOut() async {
    try {
      await _api.post('/logout');
    } catch (_) {
      // Aunque falle (sin red, token ya revocado) se cierra la sesión local.
    }
    await _tokens.clearToken();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_profileKey);
  }

  @override
  Future<Profile> fetchProfile() async {
    final json = await _api.get('/yo');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_profileKey, jsonEncode(json));
    return Profile.fromJson(json);
  }

  @override
  Future<Profile?> cachedProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_profileKey);
    if (raw == null) return null;
    try {
      return Profile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> changePassword({
    required String current,
    required String password,
    required String confirmation,
  }) =>
      _api.put('/contrasena', data: {
        'password_actual': current,
        'password': password,
        'password_confirmation': confirmation,
      });

  @override
  Future<List<LegalDocument>> fetchNotices() async {
    final json = await _api.get('/avisos');
    return [
      for (final d in (json['documentos'] as List? ?? const []))
        LegalDocument.fromJson(Map<String, dynamic>.from(d as Map)),
    ];
  }

  @override
  Future<void> acceptNotice(int versionId) =>
      _api.post('/avisos/$versionId/aceptar');
}
