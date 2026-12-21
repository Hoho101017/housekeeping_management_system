import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/features/authentication/presentation/screens/auth_ui.dart';
import 'package:housekeeping_management_system/features/authentication/providers/auth_provider.dart';
import 'package:housekeeping_management_system/features/authentication/presentation/screens/login_page.dart';
import 'package:housekeeping_management_system/features/authentication/presentation/screens/signup_page.dart';

/* Decides what the admin sees when the app starts:
   logged in + admin        -> [signedInBuilder] (your HomePage)
   logged in, not an admin  -> "not an administrator" screen with Log out
   logged out, admin exists -> Log In
   logged out, no admin yet -> Sign Up (first-time setup)

   Use it as the app's `home:` so every screen behind it needs a valid admin
   session*/
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key, required this.signedInBuilder});

  final WidgetBuilder signedInBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // When the session ends, close every screen opened on top of the
    // dashboard (customer details, workload, ...) so the login page shows.
    ref.listen<AsyncValue<Session?>>(authSessionProvider, (previous, next) {
      next.whenData((session) {
        if (session == null) {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      });
    });

    final session = ref.watch(authSessionProvider);

    return session.when(
      loading: () => const AuthLoading(),
      error: (_, __) => const _SignedOutGate(),
      data: (s) => s == null
          ? const _SignedOutGate()
          : _AdminGate(userId: s.user.id, signedInBuilder: signedInBuilder),
    );
  }
}

enum _AuthPage { login, signUp }

/* The page starts from whether an admin exists (none yet -> Sign Up), 
   and the user can switch between log in and sign up*/
class _SignedOutGate extends ConsumerStatefulWidget {
  const _SignedOutGate();

  @override
  ConsumerState<_SignedOutGate> createState() => _SignedOutGateState();
}

// Logged out: Log In, or first-time Sign Up when no admin exists yet.
class _SignedOutGateState extends ConsumerState<_SignedOutGate> {
  /// null = decide from adminExists; set when the user taps a link.
  _AuthPage? _chosen;

  @override
  Widget build(BuildContext context) {
    final adminExists = ref.watch(adminExistsProvider);

    return adminExists.when(
      loading: () => const AuthLoading(),
      error: (_, __) => AuthMessageView(
        icon: Icons.cloud_off_rounded,
        message: 'Could not reach the server.',
        actionLabel: 'Retry',
        onAction: () => ref.invalidate(adminExistsProvider),
      ),
      data: (exists) {
        final page = _chosen ?? (exists ? _AuthPage.login : _AuthPage.signUp);
        return page == _AuthPage.login
            ? LoginPage(
                onShowSignUp: () => setState(() => _chosen = _AuthPage.signUp),
              )
            : SignUpPage(
                adminExists: exists,
                onShowLogin: () => setState(() => _chosen = _AuthPage.login),
              );
      },
    );
  }
}

// Only admin can log in
class _AdminGate extends ConsumerWidget {
  const _AdminGate({required this.userId, required this.signedInBuilder});

  final String userId;
  final WidgetBuilder signedInBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(isAdminProvider(userId));

    return isAdmin.when(
      loading: () => const AuthLoading(),
      error: (_, __) => AuthMessageView(
        icon: Icons.cloud_off_rounded,
        message: 'Could not check your account.',
        actionLabel: 'Retry',
        onAction: () => ref.invalidate(isAdminProvider(userId)),
      ),
      data: (admin) => admin
          ? signedInBuilder(context)
          : AuthMessageView(
              icon: Icons.lock_outline_rounded,
              message:
                  'This account is not an administrator, so it cannot '
                  'open the dashboard.',
              actionLabel: 'Log out',
              onAction: () => ref.read(authRepositoryProvider).signOut(),
            ),
    );
  }
}
