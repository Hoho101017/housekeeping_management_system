// Covers: auth.dart, auth_repository.dart, auth_provider.dart (partly)
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/features/authentication/data/auth.dart';
import 'package:housekeeping_management_system/features/authentication/data/auth_repository.dart';
import 'package:housekeeping_management_system/features/authentication/providers/auth_provider.dart';

const _user = {
  'id': 'u1',
  'aud': 'authenticated',
  'app_metadata': <String, dynamic>{},
  'user_metadata': <String, dynamic>{},
  'created_at': '2026-01-01T00:00:00Z',
};

const _session = {
  'access_token': 'token',
  'token_type': 'bearer',
  'expires_in': 3600,
  'refresh_token': 'refresh',
  'user': _user,
};

/// A real AuthRepository talking to a fake server (no internet needed).
AuthRepository _repo(Future<(int, Object)> Function(http.Request) handler) {
  final client = SupabaseClient(
    'http://localhost',
    'anon-key',
    httpClient: MockClient((request) async {
      final (status, body) = await handler(request);
      return http.Response(
        jsonEncode(body),
        status,
        request: request,
        headers: {'content-type': 'application/json'},
      );
    }),
    authOptions: const AuthClientOptions(
      authFlowType: AuthFlowType.implicit,
      autoRefreshToken: false,
    ),
  );
  addTearDown(client.dispose);
  return AuthRepository(client);
}

Matcher _failsWith(String text) => throwsA(
  isA<AuthFailure>().having((e) => e.toString(), 'message', contains(text)),
);

void main() {
  group('Validators', () {
    test('email', () {
      expect(validateEmail(null), 'Email is required');
      expect(validateEmail('   '), 'Email is required');
      expect(validateEmail('abc'), 'Enter a valid email address');
      expect(validateEmail(' a@b.com '), isNull);
    });

    test('login password', () {
      expect(validateLoginPassword(null), 'Password is required');
      expect(validateLoginPassword('x'), isNull);
    });

    test('new password boundary (7 fails, 8 passes)', () {
      expect(validateNewPassword(''), 'Password is required');
      expect(validateNewPassword('1234567'), 'Use at least 8 characters');
      expect(validateNewPassword('12345678'), isNull);
    });

    test('confirm password', () {
      expect(validateConfirmPassword('', 'a'), 'Please confirm your password');
      expect(validateConfirmPassword('b', 'a'), 'Passwords do not match');
      expect(validateConfirmPassword('a', 'a'), isNull);
    });
  });

  group('AuthRepository', () {
    test('adminExists and isAdmin return the server answer', () async {
      final repo = _repo(
        (r) async => (200, r.url.path.endsWith('admin_exists')),
      );
      expect(await repo.adminExists(), isTrue);
      expect(await repo.isAdmin(), isFalse);
    });

    test('signIn succeeds then signOut', () async {
      final repo = _repo((r) async => (200, _session));
      await expectLater(
        repo.signIn(email: ' a@b.com ', password: 'password1'),
        completes,
      );
      await expectLater(repo.signOut(), completes);
    });

    test('signUp with a session means signed in', () async {
      final repo = _repo((r) async => (200, _session));
      expect(
        await repo.signUpFirstAdmin(email: 'a@b.com', password: 'password1'),
        SignUpResult.signedIn,
      );
    });

    test('signUp without a session needs email confirmation', () async {
      final repo = _repo((r) async => (200, _user));
      expect(
        await repo.signUpFirstAdmin(email: 'a@b.com', password: 'password1'),
        SignUpResult.needsEmailConfirmation,
      );
    });

    const errors = {
      'invalid_credentials': 'Incorrect email or password',
      'email_not_confirmed': 'confirm your email',
      'user_already_exists': 'already registered',
      'weak_password': 'too weak',
      'signup_disabled': 'turned off',
      'over_request_rate_limit': 'Too many attempts',
      'something_else': 'Something went wrong',
    };

    errors.forEach((code, message) {
      test('error "$code" shows a friendly message', () async {
        final repo = _repo(
          (r) async => (
            400,
            {
              'error_code': code,
              'msg': 'server error',
              'weak_password': {
                'reasons': ['length'],
              },
            },
          ),
        );
        await expectLater(
          repo.signIn(email: 'a@b.com', password: 'password1'),
          _failsWith(message),
        );
      });
    });

    test('network failure shows the connection message', () async {
      final repo = _repo((r) async => throw http.ClientException('offline'));
      await expectLater(
        repo.signIn(email: 'a@b.com', password: 'password1'),
        _failsWith('Could not reach the server'),
      );
      await expectLater(
        repo.signUpFirstAdmin(email: 'a@b.com', password: 'password1'),
        _failsWith('Could not reach the server'),
      );
    });

    test('signUp server rejection becomes AuthFailure', () async {
      final repo = _repo(
        (r) async => (400, {'error_code': 'signup_disabled', 'msg': 'off'}),
      );
      await expectLater(
        repo.signUpFirstAdmin(email: 'a@b.com', password: 'password1'),
        _failsWith('turned off'),
      );
    });
  });

  group('Providers', () {
    test(
      'adminExistsProvider and isAdminProvider use the repository',
      () async {
        final container = ProviderContainer(
          overrides: [
            authRepositoryProvider.overrideWithValue(
              _repo((r) async => (200, true)),
            ),
          ],
        );
        addTearDown(container.dispose);
        container.listen(adminExistsProvider, (_, _) {});
        container.listen(isAdminProvider('u1'), (_, _) {});

        expect(await container.read(adminExistsProvider.future), isTrue);
        expect(await container.read(isAdminProvider('u1').future), isTrue);
      },
    );
  });
}
