import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_config.dart';
import 'api_exception.dart';
import 'token_storage.dart';

final tokenStorageProvider = Provider<TokenStorage>((ref) => TokenStorage());

/// Avisos de la API que cambian el estado de la sesión (401 y 403 con código).
/// El controlador de autenticación los escucha.
final sessionEventsProvider = Provider<SessionEvents>((ref) => SessionEvents());

class SessionEvents {
  void Function()? onUnauthorized;
  void Function(String code)? onBlocked;
}

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(
    tokens: ref.watch(tokenStorageProvider),
    events: ref.watch(sessionEventsProvider),
  );
});

/// Cliente HTTP de la API `/api/v1`. Convierte todos los errores en [ApiException].
class ApiClient {
  ApiClient({
    required TokenStorage tokens,
    required this.events,
    Dio? dio,
  }) : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: ApiConfig.baseUrl,
              connectTimeout: ApiConfig.connectTimeout,
              receiveTimeout: ApiConfig.receiveTimeout,
              headers: {'Accept': 'application/json'},
            )) {
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await tokens.readToken();
        if (token != null) options.headers['Authorization'] = 'Bearer $token';
        handler.next(options);
      },
    ));
  }

  final Dio _dio;
  final SessionEvents events;

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? query,
  }) =>
      _send(() => _dio.get<Object?>(path, queryParameters: query));

  Future<Map<String, dynamic>> post(String path, {Object? data}) =>
      _send(() => _dio.post<Object?>(path, data: data));

  Future<Map<String, dynamic>> put(String path, {Object? data}) =>
      _send(() => _dio.put<Object?>(path, data: data));

  /// Para `POST checadas`: el 422 de "todas rechazadas" trae `resultados`
  /// en el cuerpo, así que se devuelve en lugar de lanzarse.
  Future<Map<String, dynamic>> postAllowing422(String path, {Object? data}) =>
      _send(() => _dio.post<Object?>(path, data: data), allow422: true);

  Future<Map<String, dynamic>> _send(
    Future<Response<Object?>> Function() request, {
    bool allow422 = false,
  }) async {
    try {
      final response = await request();
      return _asMap(response.data);
    } on DioException catch (e) {
      final data = e.response?.data;
      if (allow422 &&
          e.response?.statusCode == 422 &&
          data is Map &&
          data['resultados'] is List) {
        return _asMap(data);
      }
      final error = ApiException.fromDio(e);
      if (error.isUnauthorized) events.onUnauthorized?.call();
      if (error.statusCode == 403 && error.code != null) {
        events.onBlocked?.call(error.code!);
      }
      throw error;
    }
  }

  static Map<String, dynamic> _asMap(Object? data) =>
      data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
}
