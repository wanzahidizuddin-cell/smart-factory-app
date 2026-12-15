import 'package:smart_factory_qc/data/services/api_service.dart';
import 'package:smart_factory_qc/domain/models/audit_log_record.dart';

class AuditLogRepository {
  AuditLogRepository({ApiService? apiService})
      : _api = apiService ?? ApiService();

  final ApiService _api;

  Future<List<AuditLogRecord>> fetchLogs() async {
    final rows = await _api.fetchAudit();
    return rows
        .map(
          (row) => AuditLogRecord(
            id: row['_id'] as String? ?? '',
            actionType: row['action'] as String? ?? '',
            userId: row['actor'] as String? ?? '',
            module: row['entity'] as String? ?? '',
            recordId: row['entityId'] as String? ?? '',
            previousState: null,
            newState: row['detail'] is Map
                ? Map<String, dynamic>.from(row['detail'] as Map)
                : const <String, dynamic>{},
            createdAt: DateTime.tryParse(row['createdAt'] as String? ?? '') ??
                DateTime.now(),
          ),
        )
        .toList(growable: false);
  }
}
