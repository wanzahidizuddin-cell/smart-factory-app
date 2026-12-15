import 'package:smart_factory_qc/domain/models/activity_entry.dart';
import 'package:smart_factory_qc/domain/models/batch_status.dart';
import 'package:smart_factory_qc/data/services/api_service.dart';

class DashboardStats {
  const DashboardStats({
    required this.pendingDeliveries,
    required this.quarantinedDeliveries,
    required this.lowStockItems,
  });

  final int pendingDeliveries;
  final int quarantinedDeliveries;
  final int lowStockItems;
}

class DashboardRepository {
  DashboardRepository({ApiService? apiService})
      : _api = apiService ?? ApiService();

  final ApiService _api;

  Future<DashboardStats> fetchDashboardStats() async {
    final summary = await _api.fetchDashboardSummary();
    return DashboardStats(
      pendingDeliveries: (summary['pending'] as num?)?.toInt() ?? 0,
      quarantinedDeliveries: (summary['quarantined'] as num?)?.toInt() ?? 0,
      lowStockItems: (summary['lowStock'] as num?)?.toInt() ?? 0,
    );
  }

  Future<List<ActivityEntry>> fetchRecentActivity() async {
    final rows = await _api.fetchProduction();
    final recent = rows.take(5).toList(growable: false);
    final now = DateTime.now();

    return recent.map((row) {
      final unitsDefective = (row['unitsDefective'] as num?)?.toInt() ?? 0;
      final status =
          unitsDefective > 0 ? BatchStatus.quarantined : BatchStatus.passed;
      final createdAtValue =
          row['createdAt'] as String? ?? row['created_at'] as String?;
      final createdAt = createdAtValue == null
          ? now
          : DateTime.parse(createdAtValue).toLocal();
      final machine =
          row['machineId'] as String? ?? row['machine_id'] as String? ?? '';
      final defect =
          row['defectType'] as String? ?? row['defect_type'] as String? ?? '';

      return ActivityEntry(
        title: '$machine ${unitsDefective > 0 ? 'held' : 'passed'}',
        reference:
            '${defect.isEmpty ? 'Production record' : defect} • ${_formatTime(createdAt)}',
        status: status,
        minutesAgo:
            now.difference(createdAt).inMinutes.clamp(0, 1 << 31).toInt(),
      );
    }).toList(growable: false);
  }

  String _formatTime(DateTime time) {
    final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.hour < 12 ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }
}
