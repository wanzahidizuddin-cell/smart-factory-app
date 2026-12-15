import 'package:smart_factory_qc/domain/models/app_role.dart';

class UserProfile {
  const UserProfile({
    required this.id,
    required this.fullName,
    required this.employeeId,
    required this.role,
    required this.status,
    this.email = '',
  });

  factory UserProfile.fromMap(Map<String, dynamic> map) => UserProfile(
        id: map['id'] as String? ?? '',
        fullName: map['name'] as String? ?? 'Factory User',
        employeeId: map['employeeId'] as String? ?? '',
        role: map['role'] as String? ?? 'operator',
        status: 'approved',
        email: map['email'] as String? ?? '',
      );

  final String id;
  final String fullName;
  final String employeeId;
  final String role;
  final String status;
  final String email;

  AppRole get appRole => AppRole.fromDatabase(role);
}

class ProfileRepository {
  Future<UserProfile> fetchCurrentProfile() async {
    throw StateError(
      'The IRIV API has no profile endpoint. Use the login session.',
    );
  }

  Future<void> updateProfile({
    required String fullName,
    required String employeeId,
  }) async {
    throw StateError('Profile editing is not supported by the IRIV API.');
  }

  Future<void> changePassword(String password) async {
    throw StateError('Password changes are not supported by the IRIV API.');
  }

  Future<List<UserProfile>> fetchPendingUsers() async => const <UserProfile>[];

  Future<void> approveUser({
    required String userId,
    required String role,
  }) async {
    throw StateError('User management is not supported by the IRIV API.');
  }

  Future<void> rejectUser(String userId) async {
    throw StateError('User management is not supported by the IRIV API.');
  }
}
