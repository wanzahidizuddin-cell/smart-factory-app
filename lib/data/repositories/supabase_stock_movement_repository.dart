import 'package:smart_factory_qc/domain/models/inventory.dart';
import 'package:smart_factory_qc/domain/repositories/stock_movement_repository.dart';

class SupabaseStockMovementRepository implements StockMovementRepository {
  SupabaseStockMovementRepository({
    Future<void> Function()? syncPending,
  });

  @override
  Future<void> append(StockMovement movement) async {
    throw StateError(
      'Inventory editing is not supported by the IRIV API.',
    );
  }

  @override
  Future<List<StockMovement>> history({
    String? itemId,
    String? batchNumber,
  }) async =>
      const <StockMovement>[];
}
