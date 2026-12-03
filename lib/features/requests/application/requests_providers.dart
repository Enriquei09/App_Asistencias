import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/requests_repository.dart';
import '../domain/leave_request.dart';

final requestsRepositoryProvider = Provider<RequestsRepository>(
  (ref) => MockRequestsRepository(),
);

final requestsProvider =
    AsyncNotifierProvider<RequestsController, List<LeaveRequest>>(
  RequestsController.new,
);

class RequestsController extends AsyncNotifier<List<LeaveRequest>> {
  @override
  Future<List<LeaveRequest>> build() =>
      ref.read(requestsRepositoryProvider).fetchRequests();

  Future<void> create(LeaveRequest draft) async {
    final created = await ref.read(requestsRepositoryProvider).createRequest(draft);
    state = AsyncData([created, ...?state.value]);
  }
}
