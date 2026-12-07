import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';
import 'core/api/api_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es');
  // Aparece en la consola de `flutter run` / logcat: así se ve a qué servidor
  // apunta esta compilación.
  debugPrint('API_URL = ${ApiConfig.baseUrl}');
  runApp(const ProviderScope(child: App()));
}
