import 'package:smart_factory_qc/data/services/api_service.dart';
import 'package:smart_factory_qc/domain/models/batch_status.dart';
import 'package:smart_factory_qc/domain/models/inspection_record.dart';

class InspectionRepository {
  InspectionRepository({
    Future<void> Function()? syncPending,
    ApiService? apiService,
  }) : _api = apiService ?? ApiService();

  final ApiService _api;

  Future<void> submitInspection(InspectionRecord record) async {
    final result = switch (record.result) {
      BatchStatus.passed => 'pass',
      BatchStatus.failed || BatchStatus.quarantined => 'fail',
      BatchStatus.pending || BatchStatus.released => throw ArgumentError.value(
          record.result,
          'record.result',
          'An inspection result must be pass or fail.',
        ),
    };
    await _api.submitInspection(
      serial: record.serialNumber,
      batchNo: record.batchNumber,
      machineId: record.machine,
      result: result,
      defectCategory: record.defectCategory,
      photoUrl: null,
      notes: record.notes,
    );
  }
}
