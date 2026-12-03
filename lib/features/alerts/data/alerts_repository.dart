import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/alert_models.dart';

/// Guarda en el teléfono qué alertas se leyeron y las preferencias.
abstract interface class AlertsLocalStore {
  Future<Set<String>> readIds();
  Future<void> saveReadIds(Set<String> ids);
  Future<AlertSettings> settings();
  Future<void> saveSettings(AlertSettings settings);
}

class PrefsAlertsLocalStore implements AlertsLocalStore {
  static const _readKey = 'alertas_leidas';
  static const _settingsKey = 'alertas_config';

  @override
  Future<Set<String>> readIds() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_readKey) ?? const []).toSet();
  }

  @override
  Future<void> saveReadIds(Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    // Se conservan solo las más recientes para no crecer sin límite.
    final list = ids.toList();
    await prefs.setStringList(
      _readKey,
      list.length > 300 ? list.sublist(list.length - 300) : list,
    );
  }

  @override
  Future<AlertSettings> settings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_settingsKey);
    if (raw == null) return const AlertSettings();
    try {
      return AlertSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const AlertSettings();
    }
  }

  @override
  Future<void> saveSettings(AlertSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_settingsKey, jsonEncode(settings.toJson()));
  }
}
