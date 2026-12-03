/// Configuración de la API.
///
/// La URL se pasa al compilar:
///   flutter run --dart-define=API_URL=http://192.168.1.50:8000/api/v1
///
/// En un teléfono físico `127.0.0.1` es el propio teléfono: usa la IP de tu PC
/// en la red local y levanta Laravel con `php artisan serve --host=0.0.0.0`.
abstract final class ApiConfig {
  static const String baseUrl = String.fromEnvironment(
    'API_URL',
    // 10.0.2.2 es la PC vista desde el emulador de Android.
    defaultValue: 'http://10.0.2.2:8000/api/v1',
  );

  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 30);
}
