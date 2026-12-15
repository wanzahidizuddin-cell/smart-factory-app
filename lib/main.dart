import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_factory_qc/app/app_shell.dart';
import 'package:smart_factory_qc/core/theme/app_theme.dart';
import 'package:smart_factory_qc/domain/models/app_role.dart';
import 'package:smart_factory_qc/features/audit/screens/audit_log_screen.dart';
import 'package:smart_factory_qc/features/auth/screens/login_page.dart';
import 'package:smart_factory_qc/features/shared/providers/app_state.dart';
import 'package:smart_factory_qc/core/constants/app_constants.dart';
import 'package:smart_factory_qc/data/services/api_service.dart';
import 'package:smart_factory_qc/data/services/server_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final saved = await ServerConfig.load();
  ApiService.setBaseUrl(saved ?? AppConstants.apiBaseUrl);
  runApp(const ProviderScope(child: SmartFactoryApp()));
}

class SmartFactoryApp extends ConsumerWidget {
  const SmartFactoryApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'Smart Factory Quality & Inventory',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const _AuthGate(),
      routes: {
        '/home': (context) => const _AuthenticatedAppShell(),
        '/audit-logs': (context) => const _AdminRouteGuard(
              child: AuditLogScreen(),
            ),
      },
    );
  }
}

class _AuthGate extends ConsumerWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(syncServiceProvider);
    final authState = ref.watch(authStateProvider);
    return authState.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (error, stackTrace) => Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Unable to check your sign-in status.'),
              TextButton(
                onPressed: () => ref.invalidate(authStateProvider),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
      data: (state) {
        if (state == null) {
          return const LoginPage();
        }
        ref.read(syncServiceProvider).syncPending().catchError(
          (Object error, StackTrace stackTrace) {
            debugPrint('Could not resume queued actions: $error');
          },
        );
        return const _AuthenticatedAppShell();
      },
    );
  }
}

class _AdminRouteGuard extends ConsumerWidget {
  const _AdminRouteGuard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(userRoleProvider);
    return role.when(
      data: (value) =>
          value == AppRole.systemAdmin ? child : const _RedirectToHome(),
      error: (_, __) => const _RedirectToHome(),
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

class _RedirectToHome extends StatefulWidget {
  const _RedirectToHome();

  @override
  State<_RedirectToHome> createState() => _RedirectToHomeState();
}

class _RedirectToHomeState extends State<_RedirectToHome> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil('/home', (_) => false);
      }
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
}

class _AuthenticatedAppShell extends ConsumerWidget {
  const _AuthenticatedAppShell();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppShell(
      onSignOut: () async {
        final navigator = Navigator.of(context, rootNavigator: true);
        final messenger = ScaffoldMessenger.maybeOf(context);
        final container = ProviderScope.containerOf(context, listen: false);
        Object? signOutError;
        try {
          await container.read(authRepositoryProvider).signOut();
        } catch (error) {
          signOutError = error;
        }

        container
          ..invalidate(authStateProvider)
          ..invalidate(currentProfileProvider)
          ..invalidate(userRoleProvider)
          ..read(activeTabProvider.notifier).select(AppTab.home);

        if (navigator.mounted) {
          navigator.pushNamedAndRemoveUntil('/', (_) => false);
        }
        if (signOutError != null && messenger != null && messenger.mounted) {
          messenger
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(
                    'Signed out, but saved credentials could not be cleared: $signOutError'),
              ),
            );
        }
      },
    );
  }
}
