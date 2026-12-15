import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_factory_qc/app/sync_status.dart';
import 'package:smart_factory_qc/core/constants/app_constants.dart';
import 'package:smart_factory_qc/core/theme/app_colors.dart';
import 'package:smart_factory_qc/core/theme/app_theme.dart';
import 'package:smart_factory_qc/core/widgets/role_gate.dart';
import 'package:smart_factory_qc/core/widgets/responsive_content.dart';
import 'package:smart_factory_qc/core/widgets/section_label.dart';
import 'package:smart_factory_qc/data/repositories/profile_repository.dart';
import 'package:smart_factory_qc/data/repositories/settings_repository.dart';
import 'package:smart_factory_qc/data/services/api_service.dart';
import 'package:smart_factory_qc/domain/models/app_role.dart';
import 'package:smart_factory_qc/features/shared/providers/app_state.dart';
import 'package:smart_factory_qc/features/shared/widgets/server_settings_dialog.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key, required this.onSignOut});

  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final syncStatus = ref.watch(syncStatusProvider);
    final profile = ref.watch(currentProfileProvider);
    final userRole = ref.watch(userRoleProvider).valueOrNull;
    final settings = ref.watch(settingsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ResponsiveContent(
        maxWidth: 900,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.s16),
          children: [
            profile.when(
              loading: () => const Card(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.s24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
              error: (error, stackTrace) => Card(
                child: ListTile(
                  title: const Text('Unable to load your profile.'),
                  trailing: IconButton(
                    tooltip: 'Retry',
                    onPressed: () => ref.invalidate(currentProfileProvider),
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                ),
              ),
              data: (user) => _personalDetailsCard(context, ref, user),
            ),
            const SizedBox(height: AppSpacing.s16),
            _preferencesCard(ref, settings),
            const SizedBox(height: AppSpacing.s16),
            Card(
              child: SwitchListTile(
                value: syncStatus.isOffline,
                onChanged: ref.read(syncStatusProvider.notifier).setOffline,
                thumbColor: const WidgetStatePropertyAll(AppColors.white),
                activeTrackColor: AppColors.quarantined,
                title: const Text('Simulate offline',
                    style: AppTextStyles.bodyStrong),
                subtitle: const Text('Demo only', style: AppTextStyles.caption),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
              ),
            ),
            const SizedBox(height: AppSpacing.s16),
            RoleGate(
              allowedRoles: const [
                AppRole.systemAdmin,
                AppRole.shiftManager,
              ],
              child: _userManagementSection(
                context,
                ref,
                allowAdminPromotion: userRole == AppRole.systemAdmin,
              ),
            ),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.dns_rounded),
                    title: const Text('Server connection'),
                    subtitle: Text(
                      ApiService.baseUrl,
                      style: AppTextStyles.caption,
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _openServerConnection(context, ref),
                  ),
                  const Divider(height: 1),
                  RoleGate(
                    allowedRoles: const [AppRole.systemAdmin],
                    child: ListTile(
                      leading: const Icon(Icons.history_rounded),
                      title: const Text('Audit log'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () =>
                          Navigator.of(context).pushNamed('/audit-logs'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s16),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.support_agent_rounded),
                    title: const Text('Support Center',
                        style: AppTextStyles.bodyStrong),
                    subtitle: const Text(
                      'Plant contacts, server status and help',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _showSupportCenter(context, syncStatus),
                  ),
                  const Divider(height: 1),
                  const ListTile(
                    leading: Icon(Icons.info_outline_rounded),
                    title: Text('App version', style: AppTextStyles.bodyStrong),
                    trailing: Text(AppConstants.appVersion,
                        style: AppTextStyles.caption),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s24),
            SizedBox(
              height: AppSpacing.primaryButtonHeight,
              child: OutlinedButton.icon(
                onPressed: onSignOut,
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Sign out'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openServerConnection(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final oldUrl = ApiService.baseUrl;
    final saved = await showServerSettingsDialog(context);
    if (saved == null || saved == oldUrl) return;

    await ref.read(authRepositoryProvider).signOut();
    ref
      ..invalidate(authStateProvider)
      ..invalidate(currentProfileProvider);

    if (!context.mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/', (_) => false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Server changed. Sign in is required again.'),
        ),
      );
  }

  Widget _personalDetailsCard(
    BuildContext context,
    WidgetRef ref,
    UserProfile user,
  ) {
    final roleLabel = switch (user.appRole) {
      AppRole.systemAdmin || AppRole.shiftManager => 'Manager',
      AppRole.qualityInspector => 'Inspector',
      AppRole.floorWorker => 'Operator',
    };
    final roleColor = switch (user.appRole) {
      AppRole.systemAdmin || AppRole.shiftManager => AppColors.accent,
      AppRole.qualityInspector => AppColors.passedText,
      AppRole.floorWorker => AppColors.quarantinedText,
    };
    final roleBackground = switch (user.appRole) {
      AppRole.systemAdmin || AppRole.shiftManager => AppColors.accentSoft,
      AppRole.qualityInspector => AppColors.passedSoft,
      AppRole.floorWorker => AppColors.quarantinedSoft,
    };
    final initials = user.fullName
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 25,
                  backgroundColor: AppColors.accentSoft,
                  child: Text(
                    initials.isEmpty ? '?' : initials,
                    style: AppTextStyles.bodyStrong.copyWith(
                      color: AppColors.accent,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.fullName,
                        style: AppTextStyles.bodyStrong,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: AppSpacing.s4),
                      Text(
                        user.email.isEmpty
                            ? 'Email unavailable for this session'
                            : user.email,
                        style: AppTextStyles.caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.s8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s8,
                    vertical: AppSpacing.s4,
                  ),
                  decoration: BoxDecoration(
                    color: roleBackground,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    roleLabel,
                    style: AppTextStyles.caption.copyWith(
                      color: roleColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s16),
            const Divider(height: 1),
            const SizedBox(height: AppSpacing.s12),
            Row(
              children: [
                const Icon(
                  Icons.badge_outlined,
                  size: 18,
                  color: AppColors.slate500,
                ),
                const SizedBox(width: AppSpacing.s8),
                Expanded(
                  child: Text(
                    user.employeeId.isEmpty
                        ? 'Employee ID not available'
                        : 'Employee ID · ${user.employeeId}',
                    style: AppTextStyles.caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: AppSpacing.s8),
                Text(
                  user.status,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.passedText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s8),
            Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _editPersonalDetails(context, ref, user),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit details'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _changePassword(context, ref),
                  icon: const Icon(Icons.lock_outline_rounded),
                  label: const Text('Change password'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _preferencesCard(WidgetRef ref, AppSettings settings) {
    final controller = ref.read(settingsProvider.notifier);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionLabel('Preferences'),
            const SizedBox(height: AppSpacing.s12),
            DropdownButtonFormField<String>(
              initialValue: settings.language,
              decoration: const InputDecoration(labelText: 'Language'),
              items: const [
                DropdownMenuItem(value: 'en', child: Text('English')),
                DropdownMenuItem(value: 'es', child: Text('Español')),
                DropdownMenuItem(value: 'ms', child: Text('Bahasa Melayu')),
              ],
              onChanged: (value) {
                if (value != null) controller.setLanguage(value);
              },
            ),
            const SizedBox(height: AppSpacing.s12),
            DropdownButtonFormField<String>(
              initialValue: settings.currency,
              decoration: const InputDecoration(labelText: 'Currency'),
              items: const [
                DropdownMenuItem(value: 'USD', child: Text('USD')),
                DropdownMenuItem(value: 'EUR', child: Text('EUR')),
                DropdownMenuItem(value: 'MYR', child: Text('MYR')),
              ],
              onChanged: (value) {
                if (value != null) controller.setCurrency(value);
              },
            ),
            const SizedBox(height: AppSpacing.s12),
            DropdownButtonFormField<String>(
              initialValue: settings.stockUnit,
              decoration: const InputDecoration(labelText: 'Stock units'),
              items: const [
                DropdownMenuItem(value: 'kg', child: Text('Kilograms (kg)')),
                DropdownMenuItem(value: 'lbs', child: Text('Pounds (lbs)')),
                DropdownMenuItem(value: 'units', child: Text('Units')),
              ],
              onChanged: (value) {
                if (value != null) controller.setStockUnit(value);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _userManagementSection(
    BuildContext context,
    WidgetRef ref, {
    required bool allowAdminPromotion,
  }) {
    final pendingUsers = ref.watch(pendingUsersProvider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionLabel('User approval & management'),
            const SizedBox(height: AppSpacing.s8),
            pendingUsers.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(AppSpacing.s16),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, stackTrace) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Unable to load pending users.'),
                trailing: IconButton(
                  tooltip: 'Retry',
                  onPressed: () => ref.invalidate(pendingUsersProvider),
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ),
              data: (users) => users.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: AppSpacing.s8),
                      child: Text('No users are waiting for approval.',
                          style: AppTextStyles.body),
                    )
                  : Column(
                      children: [
                        for (final user in users)
                          _PendingUserTile(
                            user: user,
                            allowAdminPromotion: allowAdminPromotion,
                            onApprove: (role) => _approveUser(
                              context,
                              ref,
                              user,
                              role,
                            ),
                            onReject: () => _rejectUser(context, ref, user),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PendingUserTile extends StatelessWidget {
  const _PendingUserTile({
    required this.user,
    required this.allowAdminPromotion,
    required this.onApprove,
    required this.onReject,
  });

  final UserProfile user;
  final bool allowAdminPromotion;
  final ValueChanged<String> onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(user.fullName, style: AppTextStyles.bodyStrong),
      subtitle: Text('${user.employeeId} · Pending'),
      trailing: PopupMenuButton<String>(
        tooltip: 'Approve or reject user',
        onSelected: (role) {
          if (role == 'reject') {
            onReject();
          } else {
            onApprove(role);
          }
        },
        itemBuilder: (context) => [
          const PopupMenuItem(value: 'QA', child: Text('Approve as QA')),
          const PopupMenuItem(
            value: 'QA Lead',
            child: Text('Approve as QA Lead'),
          ),
          const PopupMenuItem(
            value: 'Warehouse',
            child: Text('Approve as Warehouse'),
          ),
          if (allowAdminPromotion)
            const PopupMenuItem(
                value: 'Admin', child: Text('Approve as Admin')),
          const PopupMenuDivider(),
          const PopupMenuItem(
            value: 'reject',
            child: Text('Reject user', style: TextStyle(color: Colors.red)),
          ),
        ],
        child: const Icon(Icons.more_vert_rounded),
      ),
    );
  }
}

Future<void> _editPersonalDetails(
  BuildContext context,
  WidgetRef ref,
  UserProfile user,
) async {
  final nameController = TextEditingController(text: user.fullName);
  final employeeIdController = TextEditingController(text: user.employeeId);
  final formKey = GlobalKey<FormState>();
  try {
    final details = await showDialog<(String, String)>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit personal details'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Full name'),
                validator: _requiredValidator,
              ),
              const SizedBox(height: AppSpacing.s12),
              TextFormField(
                controller: employeeIdController,
                decoration: const InputDecoration(labelText: 'Employee ID'),
                validator: _requiredValidator,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(
                  dialogContext,
                  (
                    nameController.text.trim(),
                    employeeIdController.text.trim(),
                  ),
                );
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (details == null) return;
    await ref.read(profileRepositoryProvider).updateProfile(
          fullName: details.$1,
          employeeId: details.$2,
        );
    ref.invalidate(currentProfileProvider);
    if (context.mounted) _showMessage(context, 'Profile details updated.');
  } catch (error) {
    if (context.mounted) {
      _showMessage(context, 'Could not update profile details: $error');
    }
  } finally {
    nameController.dispose();
    employeeIdController.dispose();
  }
}

Future<void> _changePassword(BuildContext context, WidgetRef ref) async {
  final passwordController = TextEditingController();
  final confirmationController = TextEditingController();
  final formKey = GlobalKey<FormState>();
  try {
    final password = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Change password'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: passwordController,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'New password'),
                validator: (value) => (value == null || value.length < 8)
                    ? 'Use at least 8 characters'
                    : null,
              ),
              const SizedBox(height: AppSpacing.s12),
              TextFormField(
                controller: confirmationController,
                obscureText: true,
                decoration:
                    const InputDecoration(labelText: 'Confirm new password'),
                validator: (value) => value != passwordController.text
                    ? 'Passwords do not match'
                    : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(dialogContext, passwordController.text);
              }
            },
            child: const Text('Update password'),
          ),
        ],
      ),
    );
    if (password == null) return;
    await ref.read(profileRepositoryProvider).changePassword(password);
    if (context.mounted) _showMessage(context, 'Password updated.');
  } catch (error) {
    if (context.mounted) {
      _showMessage(context, 'Could not change password: $error');
    }
  } finally {
    passwordController.dispose();
    confirmationController.dispose();
  }
}

Future<void> _approveUser(
  BuildContext context,
  WidgetRef ref,
  UserProfile user,
  String role,
) async {
  try {
    await ref.read(profileRepositoryProvider).approveUser(
          userId: user.id,
          role: role,
        );
    ref
      ..invalidate(pendingUsersProvider)
      ..invalidate(currentProfileProvider);
    if (context.mounted) {
      _showMessage(context, '${user.fullName} approved as $role.');
    }
  } catch (error) {
    if (context.mounted) {
      _showMessage(context, 'Could not approve user: $error');
    }
  }
}

Future<void> _rejectUser(
  BuildContext context,
  WidgetRef ref,
  UserProfile user,
) async {
  try {
    await ref.read(profileRepositoryProvider).rejectUser(user.id);
    ref.invalidate(pendingUsersProvider);
    if (context.mounted) _showMessage(context, '${user.fullName} rejected.');
  } catch (error) {
    if (context.mounted) _showMessage(context, 'Could not reject user: $error');
  }
}

String? _requiredValidator(String? value) =>
    value == null || value.trim().isEmpty ? 'Required' : null;

void _showSupportCenter(
  BuildContext context,
  SyncStatusState syncStatus,
) {
  showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _SupportCenterSheet(syncStatus: syncStatus),
  );
}

class _SupportCenterSheet extends StatefulWidget {
  const _SupportCenterSheet({required this.syncStatus});

  final SyncStatusState syncStatus;

  @override
  State<_SupportCenterSheet> createState() => _SupportCenterSheetState();
}

class _SupportCenterSheetState extends State<_SupportCenterSheet> {
  late final Future<ServerTestResult>? _serverCheck;

  @override
  void initState() {
    super.initState();
    _serverCheck = widget.syncStatus.isOffline
        ? null
        : ApiService.testConnection(ApiService.baseUrl);
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.s16,
          0,
          AppSpacing.s16,
          AppSpacing.s16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Smart Factory Support', style: AppTextStyles.title),
            const SizedBox(height: AppSpacing.s4),
            const Text(
              'Help for Assembly Plant 01',
              style: AppTextStyles.caption,
            ),
            const SizedBox(height: AppSpacing.s16),
            const _SupportDetail(
              icon: Icons.support_agent_rounded,
              title: 'Primary contact',
              subtitle: 'Plant system administrator',
            ),
            const SizedBox(height: AppSpacing.s8),
            const _SupportDetail(
              icon: Icons.location_on_outlined,
              title: 'Contact channel',
              subtitle:
                  'Ask the on-duty shift supervisor at the production office.',
            ),
            const SizedBox(height: AppSpacing.s16),
            const SectionLabel('Current server status'),
            const SizedBox(height: AppSpacing.s8),
            _buildServerStatus(),
            const SizedBox(height: AppSpacing.s8),
            SelectableText(
              ApiService.baseUrl,
              style: AppTextStyles.mono.copyWith(fontSize: 11),
            ),
            const SizedBox(height: AppSpacing.s16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Done'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildServerStatus() {
    if (widget.syncStatus.isOffline) {
      return const _ServerStatus(
        message: 'Offline mode — server check skipped',
        color: AppColors.quarantinedText,
        icon: Icons.cloud_off_rounded,
      );
    }

    return FutureBuilder<ServerTestResult>(
      future: _serverCheck,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _ServerStatus(
            message: 'Checking API connection…',
            color: AppColors.accent,
            icon: Icons.sync_rounded,
          );
        }
        if (snapshot.hasError) {
          return _ServerStatus(
            message: 'Status unavailable: ${snapshot.error}',
            color: AppColors.failedText,
            icon: Icons.error_outline_rounded,
          );
        }
        final result = snapshot.data;
        if (result == null || !result.success) {
          return _ServerStatus(
            message: result?.message ?? 'Server status unavailable',
            color: AppColors.failedText,
            icon: Icons.error_outline_rounded,
          );
        }
        return _ServerStatus(
          message: result.message,
          color: AppColors.passedText,
          icon: Icons.check_circle_outline_rounded,
        );
      },
    );
  }
}

class _SupportDetail extends StatelessWidget {
  const _SupportDetail({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppColors.accent),
        const SizedBox(width: AppSpacing.s12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: AppTextStyles.bodyStrong.copyWith(fontSize: 14)),
              const SizedBox(height: AppSpacing.s4),
              Text(subtitle, style: AppTextStyles.caption),
            ],
          ),
        ),
      ],
    );
  }
}

class _ServerStatus extends StatelessWidget {
  const _ServerStatus({
    required this.message,
    required this.color,
    required this.icon,
  });

  final String message;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: AppSpacing.s8),
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.caption.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

void _showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
