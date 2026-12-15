import 'dart:convert';
import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:smart_factory_qc/core/constants/app_constants.dart';
import 'package:smart_factory_qc/data/services/api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiAuthSession {
  const ApiAuthSession({
    required this.token,
    required this.user,
  });

  final String token;
  final Map<String, dynamic> user;
}

class AuthRepository {
  AuthRepository({
    ApiService? apiService,
    FlutterSecureStorage? storage,
  })  : _api = apiService ?? ApiService(),
        _storage = storage ?? const FlutterSecureStorage();

  final ApiService _api;
  final FlutterSecureStorage _storage;
  final StreamController<ApiAuthSession?> _authStateChanges =
      StreamController<ApiAuthSession?>.broadcast(sync: true);
  ApiAuthSession? _currentSession;
  bool _signedOut = false;

  Future<ApiAuthSession> signIn({
    required String email,
    required String password,
  }) async {
    final response = await _api.login(
      username: email,
      password: password,
    );
    final token = response['token'] as String?;
    final role = response['role'] as String?;
    final name = response['name'] as String?;
    if (token == null || role == null || name == null) {
      throw StateError('Login response did not contain token, role, or name.');
    }
    final user = <String, dynamic>{
      'role': role,
      'name': name,
      'email': email.trim().toLowerCase(),
    };
    final session = ApiAuthSession(
      token: token,
      user: Map<String, dynamic>.from(user),
    );
    await _storage.write(
      key: AppConstants.authTokenKey,
      value: token,
    );
    await _storage.write(
      key: AppConstants.authUserKey,
      value: jsonEncode(session.user),
    );
    _api.setToken(token);
    _currentSession = session;
    _signedOut = false;
    _authStateChanges.add(session);
    return session;
  }

  Stream<ApiAuthSession?> watchAuthState() async* {
    yield await restoreSession();
    yield* _authStateChanges.stream;
  }

  Future<ApiAuthSession?> restoreSession() async {
    if (_signedOut) return null;
    final token = await _storage.read(key: AppConstants.authTokenKey);
    final userJson = await _storage.read(key: AppConstants.authUserKey);
    if (token == null || token.isEmpty || userJson == null) return null;
    final user = jsonDecode(userJson);
    if (user is! Map) return null;
    final session = ApiAuthSession(
      token: token,
      user: Map<String, dynamic>.from(user),
    );
    _api.setToken(token);
    _currentSession = session;
    return session;
  }

  Future<void> signOut() async {
    _api.setToken(null);
    _currentSession = null;
    _signedOut = true;
    _authStateChanges.add(null);

    final secureStorageCleanup = Future.wait<void>([
      _storage.delete(key: AppConstants.authTokenKey),
      _storage.delete(key: AppConstants.authUserKey),
    ]);
    final preferencesCleanup = _clearSharedPreferencesSession();
    await Future.wait<void>([secureStorageCleanup, preferencesCleanup]);
  }

  ApiAuthSession? get currentSession => _currentSession;

  Future<void> _clearSharedPreferencesSession() async {
    final preferences = await SharedPreferences.getInstance();
    await Future.wait([
      preferences.remove(AppConstants.authTokenKey),
      preferences.remove(AppConstants.authUserKey),
    ]);
  }

  Future<void> dispose() => _authStateChanges.close();
}
