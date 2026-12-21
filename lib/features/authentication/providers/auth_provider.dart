import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/features/authentication/data/auth_repository.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(Supabase.instance.client),
);

/// The current login session: the stored one first, then every change
/// (log in, log out, token refresh). null means logged out.
final authSessionProvider = StreamProvider<Session?>((ref) async* {
  final auth = Supabase.instance.client.auth;
  yield auth.currentSession;
  yield* auth.onAuthStateChange.map((state) => state.session);
});

/// Does any admin account exist yet? false -> show first-time Sign Up.
final adminExistsProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(authRepositoryProvider).adminExists(),
);

/// Is this logged-in user an admin? Keyed by user id so switching accounts
/// asks again.
final isAdminProvider = FutureProvider.autoDispose.family<bool, String>(
  (ref, userId) => ref.watch(authRepositoryProvider).isAdmin(),
);
