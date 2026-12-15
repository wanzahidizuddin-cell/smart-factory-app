import 'package:smart_factory_qc/data/services/api_service.dart';
import 'package:smart_factory_qc/domain/models/batch_status.dart';
import 'package:smart_factory_qc/domain/models/inspection_record.dart';

class QcRepository {
  QcRepository({ApiService? apiService}) : _api = apiService ?? ApiService();

  final ApiService _api;

  Future<List<InspectionRecord>> fetchInspections() async {
    final rows = await _api.fetchInspections();
    return rows
        .whereType<Map>()
        .map((row) => _inspectionFromMap(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }

  InspectionRecord _inspectionFromMap(Map<String, dynamic> map) {
    final result = switch (map['result'] as String?) {
      'pass' => BatchStatus.passed,
      'fail' => BatchStatus.failed,
      final value => throw FormatException(
          'Unsupported inspection result: $value',
        ),
    };

    return InspectionRecord(
      serialNumber: map['serial'] as String? ?? '',
      batchNumber: map['batchNo'] as String? ?? '',
      machine: map['machineId'] as String? ?? '',
      result: result,
      defectCategory: map['defectCategory'] as String? ?? '',
      notes: map['notes'] as String? ?? '',
      photoCount: map['photoUrl'] == null ? 0 : 1,
      inspector: map['inspector'] as String? ?? '',
      recordedAt: map['createdAt'] as String? ?? '',
    );
  }
}
