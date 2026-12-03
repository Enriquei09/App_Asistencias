import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

/// Guarda el token de Sanctum y el identificador del dispositivo en el
/// almacenamiento seguro (Keychain / Keystore).
class TokenStorage {
  TokenStorage([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _tokenKey = 'api_token';
  static const _deviceKey = 'device_id';

  String? _cachedToken;

  Future<String?> readToken() async =>
      _cachedToken ??= await _storage.read(key: _tokenKey);

  Future<void> saveToken(String token) async {
    _cachedToken = token;
    await _storage.write(key: _tokenKey, value: token);
  }

  Future<void> clearToken() async {
    _cachedToken = null;
    await _storage.delete(key: _tokenKey);
  }

  /// Identificador estable del teléfono. El backend emite un token por
  /// dispositivo y bloquea iniciar sesión en un segundo dispositivo.
  Future<String> deviceId() async {
    final existing = await _storage.read(key: _deviceKey);
    if (existing != null) return existing;
    final id = 'app-${const Uuid().v4()}';
    await _storage.write(key: _deviceKey, value: id);
    return id;
  }
}
