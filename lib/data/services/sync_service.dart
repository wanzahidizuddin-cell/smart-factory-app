import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:smart_factory_qc/data/local/local_db_service.dart';

typedef SyncStateUpdater = void Function({
  int? pendingRecords,
  bool? isSyncing,
  String? errorMessage,
  bool? clearError,
});

class SyncService {
  SyncService({
    required this.canSync,
    required this.onNetworkChanged,
    required this.onStateChanged,
    Connectivity? connectivity,
  }) : _connectivity = connectivity ?? Connectivity();

  final bool Function() canSync;
  final ValueChanged<bool> onNetworkChanged;
  final SyncStateUpdater onStateChanged;
  final Connectivity _connectivity;
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  Timer? _pollingTimer;
  bool _started = false;
  bool _syncing = false;

  Future<void> start() async {
    if (_started) return;
    _started = true;
    try {
      final database = await LocalDbService.open();
      await database.recoverInterruptedActions();
      await _refreshPendingCount(database);
      if (defaultTargetPlatform == TargetPlatform.windows) {
        _pollingTimer = Timer.periodic(
          const Duration(seconds: 15),
          (_) => _pollConnectivity(),
        );
        await _pollConnectivity();
      } else {
        _subscription = _connectivity.onConnectivityChanged.listen(
          _handleConnectivity,
          onError: (Object error, StackTrace stackTrace) {
            _reportError(error);
            debugPrintStack(stackTrace: stackTrace);
          },
        );
        final connectivity = await _connectivity.checkConnectivity();
        await _handleConnectivity(connectivity);
      }
    } catch (error, stackTrace) {
      _reportError(error);
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> _pollConnectivity() async {
    try {
      await _handleConnectivity(await _connectivity.checkConnectivity());
    } catch (error, stackTrace) {
      _reportError(error);
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> _handleConnectivity(List<ConnectivityResult> results) async {
    final isOffline = results.every(
      (result) => result == ConnectivityResult.none,
    );
    onNetworkChanged(isOffline);
    if (!isOffline && canSync()) {
      try {
        await syncPending();
      } catch (error, stackTrace) {
        _reportError(error);
        debugPrintStack(stackTrace: stackTrace);
      }
    }
  }

  Future<void> syncPending() async {
    final database = await LocalDbService.open();
    await _refreshPendingCount(database);
    if (_syncing || !canSync()) return;

    _syncing = true;
    onStateChanged(isSyncing: true, clearError: true);
    final failures = <Object>[];
    try {
      final actions = await database.pendingActions();
      for (final action in actions) {
        try {
          await database.markSyncing(action.id);
          await _execute(action);
          await database.removeAction(action.id);
        } catch (error, stackTrace) {
          await database.markFailed(action.id, error);
          failures.add(error);
          debugPrintStack(stackTrace: stackTrace);
        }
      }

      final pendingCount = await database.pendingActionCount();
      if (failures.isNotEmpty) {
        final message =
            '${failures.length} queued action(s) could not be synchronized. '
            'They remain queued for retry. First error: ${failures.first}';
        onStateChanged(pendingRecords: pendingCount, errorMessage: message);
        throw StateError(message);
      }
      onStateChanged(pendingRecords: pendingCount, clearError: true);
    } finally {
      _syncing = false;
      onStateChanged(isSyncing: false);
    }
  }

  Future<void> _execute(SyncQueueEntry action) async {
    throw StateError(
      'Offline actions are disabled: ${action.actionType}',
    );
  }

  Future<void> _refreshPendingCount(LocalDbService database) async {
    onStateChanged(pendingRecords: await database.pendingActionCount());
  }

  void _reportError(Object error) {
    onStateChanged(errorMessage: error.toString());
    debugPrint('Sync service error: $error');
  }

  Future<void> dispose() async {
    _pollingTimer?.cancel();
    await _subscription?.cancel();
  }
}
