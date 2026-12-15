import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class SyncQueueEntry {
  const SyncQueueEntry({
    required this.id,
    required this.actionType,
    required this.payload,
    required this.status,
    required this.attemptCount,
  });

  final String id;
  final String actionType;
  final Map<String, dynamic> payload;
  final String status;
  final int attemptCount;
}

class LocalDbService {
  LocalDbService._(this._preferences);

  static Future<LocalDbService>? _instanceFuture;
  final SharedPreferences _preferences;

  static Future<LocalDbService> open() async {
    final existing = _instanceFuture;
    if (existing != null) return existing;
    final opening = SharedPreferences.getInstance().then(
      (preferences) => LocalDbService._(preferences),
    );
    _instanceFuture = opening;
    try {
      return await opening;
    } catch (_) {
      _instanceFuture = null;
      rethrow;
    }
  }

  Future<String> enqueueAction({
    required String actionType,
    required Map<String, dynamic> payload,
  }) async {
    throw StateError(
      'Offline actions are disabled. Submit records while connected to the API.',
    );
  }

  Future<List<SyncQueueEntry>> pendingActions() async =>
      const <SyncQueueEntry>[];

  Future<int> pendingActionCount() async => 0;

  Future<void> markSyncing(String id) async {}

  Future<void> markFailed(String id, Object error) async {}

  Future<void> removeAction(String id) async {}

  Future<void> recoverInterruptedActions() async {}

  Future<void> saveCache(String key, Object payload) async {
    await _preferences.setString(
      'cache_$key',
      jsonEncode(payload),
    );
  }

  Future<Object?> readCache(String key) async {
    final value = _preferences.getString('cache_$key');
    return value == null ? null : jsonDecode(value);
  }
}
