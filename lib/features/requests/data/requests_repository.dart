import '../domain/leave_request.dart';

abstract interface class RequestsRepository {
  Future<List<LeaveRequest>> fetchRequests();
  Future<LeaveRequest> createRequest(LeaveRequest draft);
}

/// Solo en memoria: la API (`/api/v1`) todavía no tiene endpoints de
/// vacaciones ni bajas por emergencia.
///
/// TODO(api): reemplazar por la implementación HTTP cuando exista el endpoint.
class MockRequestsRepository implements RequestsRepository {
  final List<LeaveRequest> _items = [];
  int _seq = 100;

  @override
  Future<List<LeaveRequest>> fetchRequests() async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    return List.unmodifiable(_items);
  }

  @override
  Future<LeaveRequest> createRequest(LeaveRequest draft) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    final created = LeaveRequest(
      id: 'req-${_seq++}',
      type: draft.type,
      status: RequestStatus.inReview,
      startDate: draft.startDate,
      days: draft.days,
      emergencyType: draft.emergencyType,
      description: draft.description,
      contactPhone: draft.contactPhone,
      attachment: draft.attachment,
    );
    _items.insert(0, created);
    return created;
  }
}
