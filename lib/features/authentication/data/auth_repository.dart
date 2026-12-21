import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/features/authentication/data/auth.dart';

class AuthRepository {
  AuthRepository(this._client);

  final SupabaseClient _client;

  // True when at least one admin account exists. Decides whether the app
  // shows Log In or the first-time Sign Up.
  Future<bool> adminExists() async {
    final result = await _client.rpc('admin_exists');
    return result == true;
  }

  // True when the logged-in user is in the admin list
  Future<bool> isAdmin() async {
    final result = await _client.rpc('is_admin');
    return result == true;
  }

  // Logs in with email and password. On success the auth session changes
  // and AuthGate takes over.
  /// Throws [AuthFailure] with a message that can be shown on screen.
  Future<void> signIn({required String email, required String password}) async {
    try {
      await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
    } on AuthException catch (e) {
      throw AuthFailure(_messageFor(e));
    } catch (_) {
      throw const AuthFailure(_connectionMessage);
    }
  }

  /* Creates the first admin account. The database makes the first account
     that is ever created the admin (see the migration), later accounts get
     no access*/
  /// Throws [AuthFailure] with a message that can be shown on screen.
  Future<SignUpResult> signUpFirstAdmin({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _client.auth.signUp(
        email: email.trim(),
        password: password,
      );
      return response.session != null
          ? SignUpResult.signedIn
          : SignUpResult.needsEmailConfirmation;
    } on AuthException catch (e) {
      throw AuthFailure(_messageFor(e));
    } catch (_) {
      throw const AuthFailure(_connectionMessage);
    }
  }

  Future<void> signOut() => _client.auth.signOut();
}

const _connectionMessage =
    'Could not reach the server. Check your internet connection and try again.';

String _messageFor(AuthException e) {
  if (e is AuthRetryableFetchException) return _connectionMessage;

  final code = e.code ?? '';
  final text = e.message.toLowerCase();

  if (code == 'invalid_credentials' || text.contains('invalid login')) {
    return 'Incorrect email or password.';
  }
  if (code == 'email_not_confirmed' || text.contains('not confirmed')) {
    return 'Please confirm your email first, then log in.';
  }
  if (code == 'user_already_exists' || text.contains('already registered')) {
    return 'This email is already registered. Log in instead.';
  }
  if (code == 'weak_password') {
    return 'Password is too weak. Use at least $minPasswordLength characters.';
  }
  if (code == 'signup_disabled') {
    return 'Sign-up is turned off. Ask an administrator to create your '
        'account.';
  }
  if (code.contains('rate_limit')) {
    return 'Too many attempts. Please wait a moment and try again.';
  }
  return 'Something went wrong. Please try again.';
}
