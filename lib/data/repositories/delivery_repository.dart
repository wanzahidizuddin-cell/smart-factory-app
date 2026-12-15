import 'package:smart_factory_qc/domain/models/batch_status.dart';
import 'package:smart_factory_qc/domain/models/delivery.dart';
import 'package:smart_factory_qc/data/services/api_service.dart';

class DeliveryRepository {
  DeliveryRepository({ApiService? apiService})
      : _api = apiService ?? ApiService();

  final ApiService _api;

  Future<List<Delivery>> fetchDeliveries() async {
    final rows = await _api.fetchDeliveries();
    return rows
        .whereType<Map>()
        .map((row) => _deliveryFromJson(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }

  Delivery _deliveryFromJson(Map<String, dynamic> json) {
    final status = switch (json['status'] as String) {
      'Passed' || 'passed' => BatchStatus.passed,
      'Quarantined' || 'quarantined' => BatchStatus.quarantined,
      'Released' || 'released' => BatchStatus.released,
      'Pending' || 'pending' => BatchStatus.pending,
      final value => throw FormatException(
          'Unsupported delivery status: $value',
        ),
    };

    final rawFailReasons = json['failReasons'];
    final failReasons = rawFailReasons is List
        ? rawFailReasons.whereType<String>().join(' ')
        : rawFailReasons?.toString() ?? '';

    return Delivery(
      id: json['id'] as String? ?? json['_id'] as String? ?? '',
      batchNumber: json['batchNo'] as String? ?? json['batch_number'] as String,
      supplier: json['supplier'] as String? ?? '',
      material:
          json['productName'] as String? ?? json['material'] as String? ?? '',
      quantity: ((json['qty'] ?? json['quantity']) as num).toDouble(),
      unit: json['unit'] as String? ?? 'unit',
      status: status,
      needsReview: json['needs_review'] as bool? ??
          ((json['status']?.toString().toLowerCase() ?? '') == 'pending'),
      materialCode:
          json['sku'] as String? ?? json['material_code'] as String? ?? '',
      packaging: json['packaging'] as String? ?? '',
      receivedAt:
          json['receivedAt'] as String? ?? json['createdAt'] as String? ?? '',
      inspectionNotes:
          json['notes'] as String? ?? json['inspection_notes'] as String? ?? '',
      holdReason: failReasons,
      releaseNote: json['reviewNote'] as String? ??
          json['release_note'] as String? ??
          '',
      authorisedBy: json['authorized_by'] as String? ?? '',
      authorisedAt: json['authorized_at'] as String? ?? '',
    );
  }
}
