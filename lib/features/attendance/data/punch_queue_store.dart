import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/attendance_models.dart';

/// Persiste las checadas que aún no confirma el servidor, para enviarlas
/// cuando vuelva la conexión (la API acepta lotes con `uuid` idempotente).
abstract interface class PunchQueueStore {
  Future<List<PendingPunch>> load();
  Future<void> save(List<PendingPunch> queue);

  /// Copia la foto a un lugar permanente (la de la cámara vive en caché).
  Future<String> keepPhoto(String tempPath, String uuid);
  Future<void> deletePhoto(String? path);
}

class LocalPunchQueueStore implements PunchQueueStore {
  static const _key = 'cola_checadas';

  @override
  Future<List<PendingPunch>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return [];
    try {
      return [
        for (final j in jsonDecode(raw) as List)
          PendingPunch.fromJson(Map<String, dynamic>.from(j as Map)),
      ];
    } catch (_) {
      return [];
    }
  }

  @override
  Future<void> save(List<PendingPunch> queue) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode([for (final p in queue) p.toJson()]),
    );
  }

  @override
  Future<String> keepPhoto(String tempPath, String uuid) async {
    final dir = Directory(
      '${(await getApplicationDocumentsDirectory()).path}/checadas',
    );
    await dir.create(recursive: true);
    final target = '${dir.path}/$uuid.jpg';
    await File(tempPath).copy(target);
    return target;
  }

  @override
  Future<void> deletePhoto(String? path) async {
    if (path == null) return;
    final file = File(path);
    if (await file.exists()) await file.delete();
  }
}
