class AuditLogService {
  Future<void> record({
    required String actionId,
    required String actionType,
    required String userId,
    required String module,
    required String recordId,
    required Map<String, dynamic>? previousState,
    required Map<String, dynamic> newState,
  }) async {}
}
