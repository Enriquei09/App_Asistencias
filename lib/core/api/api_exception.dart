import 'package:dio/dio.dart';

/// Error de la API ya traducido a algo que se puede mostrar al empleado.
class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.code,
    this.fieldErrors = const {},
    this.isNetwork = false,
  });

  final String message;
  final int? statusCode;

  /// `codigo` que manda el backend: `cambio_contrasena`, `aceptacion_pendiente`.
  final String? code;

  /// Errores de validación de Laravel (`errors`): campo -> mensajes.
  final Map<String, List<String>> fieldErrors;

  /// No hubo respuesta del servidor (sin conexión, timeout, DNS...).
  final bool isNetwork;

  bool get isUnauthorized => statusCode == 401;

  String? fieldError(String field) => fieldErrors[field]?.firstOrNull;

  factory ApiException.fromDio(DioException e) {
    final response = e.response;
    if (response == null) {
      return const ApiException(
        'No hay conexión con el servidor. Revisa tu internet.',
        isNetwork: true,
      );
    }

    final data = response.data;
    final status = response.statusCode;
    String? message;
    String? code;
    var fieldErrors = <String, List<String>>{};

    if (data is Map) {
      message = data['message'] as String?;
      code = data['codigo'] as String?;
      final errors = data['errors'];
      if (errors is Map) {
        fieldErrors = {
          for (final entry in errors.entries)
            entry.key.toString(): [
              for (final m in (entry.value as List? ?? const [])) m.toString(),
            ],
        };
        // Laravel pone en `message` el primer error; se prefiere el del campo.
        message = fieldErrors.values.expand((l) => l).firstOrNull ?? message;
      }
    }

    return ApiException(
      message ?? _defaultMessage(status),
      statusCode: status,
      code: code,
      fieldErrors: fieldErrors,
    );
  }

  static String _defaultMessage(int? status) => switch (status) {
        401 => 'Tu sesión expiró. Inicia sesión de nuevo.',
        403 => 'No tienes permiso para esta acción.',
        404 => 'No se encontró la información.',
        429 => 'Demasiados intentos. Espera un momento.',
        final s? when s >= 500 => 'El servidor tuvo un problema. Intenta más tarde.',
        _ => 'Ocurrió un error inesperado.',
      };

  @override
  String toString() => message;
}
