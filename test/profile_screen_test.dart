import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_factory_qc/app/sync_status.dart';
import 'package:smart_factory_qc/core/constants/app_constants.dart';
import 'package:smart_factory_qc/data/repositories/dashboard_repository.dart';
import 'package:smart_factory_qc/data/repositories/auth_repository.dart';
import 'package:smart_factory_qc/data/repositories/qc_repository.dart';
import 'package:smart_factory_qc/data/services/sync_service.dart';
import 'package:smart_factory_qc/domain/models/activity_entry.dart';
import 'package:smart_factory_qc/domain/models/inspection_record.dart';
import 'package:smart_factory_qc/features/shared/providers/app_state.dart';
import 'package:smart_factory_qc/features/profile/profile_screen.dart';
import 'package:smart_factory_qc/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('repository sign out clears stored credentials and emits signed out',
      () async {
    const user = {
      'name': 'Operator',
      'email': 'operator@example.test',
      'role': 'operator',
    };
    FlutterSecureStorage.setMockInitialValues({
      AppConstants.authTokenKey: 'saved-jwt',
      AppConstants.authUserKey: jsonEncode(user),
    });
    SharedPreferences.setMockInitialValues({
      AppConstants.authTokenKey: 'saved-jwt',
      AppConstants.authUserKey: jsonEncode(user),
    });

    final repository = AuthRepository();
    final events = <ApiAuthSession?>[];
    final firstEvent = Completer<void>();
    final subscription = repository.watchAuthState().listen((session) {
      events.add(session);
      if (!firstEvent.isCompleted) firstEvent.complete();
    });
    await firstEvent.future;
    await Future<void>.delayed(Duration.zero);

    await repository.signOut();

    const secureStorage = FlutterSecureStorage();
    final preferences = await SharedPreferences.getInstance();
    expect(await secureStorage.read(key: AppConstants.authTokenKey), isNull);
    expect(await secureStorage.read(key: AppConstants.authUserKey), isNull);
    expect(preferences.containsKey(AppConstants.authTokenKey), isFalse);
    expect(preferences.containsKey(AppConstants.authUserKey), isFalse);
    expect(repository.currentSession, isNull);
    expect(events.last, isNull);

    await subscription.cancel();
    await repository.dispose();
  });

  testWidgets('profile shows account details and support server status',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith(
            (ref) => Stream<ApiAuthSession?>.value(
              const ApiAuthSession(
                token: 'test-token',
                user: {
                  'name': 'A. Patel',
                  'email': 'apatel@example.test',
                  'role': 'inspector',
                },
              ),
            ),
          ),
          syncStatusProvider.overrideWith(
            (ref) => SyncStatusController()..setOffline(true),
          ),
        ],
        child: const MaterialApp(
          home: ProfileScreen(onSignOut: _noop),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('A. Patel'), findsOneWidget);
    expect(find.text('apatel@example.test'), findsOneWidget);
    expect(find.text('Inspector'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('v2.0.0'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('v2.0.0'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Support Center'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Support Center'));
    await tester.pumpAndSettle();

    expect(find.text('Smart Factory Support'), findsOneWidget);
    expect(find.textContaining('Assembly Plant 01'), findsOneWidget);
    expect(find.text('Plant system administrator'), findsOneWidget);
    expect(find.text('Offline mode — server check skipped'), findsOneWidget);
  });

  testWidgets('sign out clears the session and returns to login',
      (tester) async {
    final repository = _MemoryAuthRepository(
      const ApiAuthSession(
        token: 'test-token',
        user: {
          'name': 'Operator',
          'email': 'operator@example.test',
          'role': 'operator',
        },
      ),
    );
    addTearDown(repository.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(repository),
          syncStatusProvider.overrideWith(
            (ref) => SyncStatusController()..setOffline(true),
          ),
          syncServiceProvider.overrideWithValue(_IdleSyncService()),
          dashboardRepositoryProvider.overrideWithValue(
            _EmptyDashboardRepository(),
          ),
          qcRepositoryProvider.overrideWithValue(_EmptyQcRepository()),
          deliveryFetcherProvider.overrideWithValue(() async => []),
          inventoryFetcherProvider.overrideWithValue(() async => []),
        ],
        child: const SmartFactoryApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Profile'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.scrollUntilVisible(
      find.text('Sign out'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Sign out'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(repository.currentSession, isNull);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Server settings'), findsOneWidget);
  });
}

Future<void> _noop() async {}

class _MemoryAuthRepository extends AuthRepository {
  _MemoryAuthRepository(this._session);

  ApiAuthSession? _session;
  final StreamController<ApiAuthSession?> _changes =
      StreamController<ApiAuthSession?>.broadcast(sync: true);

  @override
  ApiAuthSession? get currentSession => _session;

  @override
  Stream<ApiAuthSession?> watchAuthState() async* {
    yield _session;
    yield* _changes.stream;
  }

  @override
  Future<void> signOut() async {
    _session = null;
    _changes.add(null);
  }

  @override
  Future<void> dispose() async {
    await _changes.close();
    await super.dispose();
  }
}

class _IdleSyncService extends SyncService {
  _IdleSyncService()
      : super(
          canSync: () => false,
          onNetworkChanged: (_) {},
          onStateChanged: ({
            int? pendingRecords,
            bool? isSyncing,
            String? errorMessage,
            bool? clearError,
          }) {},
        );

  @override
  Future<void> syncPending() async {}
}

class _EmptyDashboardRepository extends DashboardRepository {
  @override
  Future<DashboardStats> fetchDashboardStats() async => const DashboardStats(
        pendingDeliveries: 0,
        quarantinedDeliveries: 0,
        lowStockItems: 0,
      );

  @override
  Future<List<ActivityEntry>> fetchRecentActivity() async => const [];
}

class _EmptyQcRepository extends QcRepository {
  @override
  Future<List<InspectionRecord>> fetchInspections() async => const [];
}
