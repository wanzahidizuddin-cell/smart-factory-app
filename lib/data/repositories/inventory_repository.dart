import 'dart:async';
import 'package:dio/dio.dart';
import 'package:smart_factory_qc/data/local/local_db_service.dart';
import 'package:smart_factory_qc/domain/models/inventory.dart';
import 'package:smart_factory_qc/data/services/api_service.dart';

class InventoryRepository {
  InventoryRepository({ApiService? apiService})
      : _api = apiService ?? ApiService();

  final ApiService _api;

  Future<List<InventoryItem>> fetchInventory({bool preferCache = false}) async {
    final localDatabase = await LocalDbService.open();
    if (preferCache) {
      final cachedRows = await localDatabase.readCache('inventory_items');
      if (cachedRows == null) {
        throw StateError(
          'Inventory has not been synchronized to this device yet.',
        );
      }
      return _inventoryItemsFromCache(cachedRows);
    }

    try {
      final rows = await _api.fetchInventory();
      final mappedRows =
          rows.map((row) => Map<String, dynamic>.from(row as Map)).toList();
      await localDatabase.saveCache('inventory_items', mappedRows);
      final locations = mappedRows
          .map((row) => row['location'] ?? row['rack_location'])
          .whereType<String>()
          .toSet()
          .toList()
        ..sort();
      await localDatabase.saveCache('inventory_locations', locations);
      return mappedRows.map(_inventoryItemFromJson).toList(growable: false);
    } on TimeoutException catch (error) {
      return _readCachedInventory(localDatabase, error);
    } on DioException catch (error) {
      return _readCachedInventory(localDatabase, error);
    }
  }

  Future<List<InventoryItem>> _readCachedInventory(
    LocalDbService database,
    Object networkError,
  ) async {
    final cachedRows = await database.readCache('inventory_items');
    if (cachedRows == null) {
      throw StateError(
        'Inventory request failed ($networkError), and this device has no '
        'cached inventory.',
      );
    }
    return _inventoryItemsFromCache(cachedRows);
  }

  List<InventoryItem> _inventoryItemsFromCache(Object cachedRows) =>
      (cachedRows as List<dynamic>)
          .map(
            (row) => _inventoryItemFromJson(
              Map<String, dynamic>.from(row as Map),
            ),
          )
          .toList(growable: false);

  InventoryItem _inventoryItemFromJson(Map<String, dynamic> json) {
    return InventoryItem(
      id: json['id'] as String? ?? json['_id'] as String? ?? '',
      sku: json['itemCode'] as String? ?? json['sku'] as String? ?? '',
      name: json['itemName'] as String? ?? json['name'] as String? ?? '',
      unit: json['unit'] as String? ?? 'unit',
      rackLocation:
          json['location'] as String? ?? json['rack_location'] as String? ?? '',
      currentQuantity:
          ((json['stockQty'] ?? json['current_quantity']) as num).toDouble(),
      reorderLevel:
          ((json['reorderLevel'] ?? json['reorder_level']) as num).toDouble(),
      targetLevel: ((json['targetLevel'] ??
              json['target_level'] ??
              json['reorderLevel'] ??
              json['reorder_level']) as num)
          .toDouble(),
      supplier: json['supplier'] as String? ?? 'Smart Factory Supply',
      specifications:
          json['specifications'] as String? ?? 'Standard production material',
    );
  }
}
