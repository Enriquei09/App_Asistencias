import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/conformity.dart';
import 'attendance_providers.dart';

final conformitiesProvider =
    AsyncNotifierProvider<ConformitiesController, List<Conformity>>(
  ConformitiesController.new,
);

class ConformitiesController extends AsyncNotifier<List<Conformity>> {
  @override
  Future<List<Conformity>> build() =>
      ref.watch(attendanceRepositoryProvider).fetchConformities();

  /// Responde la conformidad y recarga la lista (el backend devuelve el estado).
  Future<void> answer(int id, {required bool agree, String? reason}) async {
    await ref
        .read(attendanceRepositoryProvider)
        .answerConformity(id, agree: agree, reason: reason);
    ref.invalidateSelf();
    await future;
  }
}

final conformityByIdProvider = Provider.family<Conformity?, int>((ref, id) {
  final list = ref.watch(conformitiesProvider).value ?? const [];
  return list.where((c) => c.id == id).firstOrNull;
});

final pendingConformitiesProvider = Provider<List<Conformity>>((ref) {
  final list = ref.watch(conformitiesProvider).value ?? const [];
  return list.where((c) => c.isPending).toList();
});
