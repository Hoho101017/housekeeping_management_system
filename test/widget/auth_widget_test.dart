// Covers: AuthGate, LoginPage, SignUpPage, auth_ui.dart
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:housekeeping_management_system/features/authentication/data/auth.dart';
import 'package:housekeeping_management_system/features/authentication/data/auth_repository.dart';
// Change this path if your AuthGate file has another name or folder.
import 'package:housekeeping_management_system/features/authentication/presentation/screens/auth_gate.dart';
import 'package:housekeeping_management_system/features/authentication/providers/auth_provider.dart';

class FakeAuthRepository implements AuthRepository {
  bool exists = true;
  bool admin = true;
  bool failAdminExists = false;
  bool failIsAdmin = false;
  String? failure;
  SignUpResult signUpResult = SignUpResult.needsEmailConfirmation;
  Completer<void>? signInGate;
  int signInCalls = 0;
  int signUpCalls = 0;
  int signOutCalls = 0;

  @override
  Future<bool> adminExists() async {
    if (failAdminExists) throw Exception('offline');
    return exists;
  }

  @override
  Future<bool> isAdmin() async {
    if (failIsAdmin) throw Exception('offline');
    return admin;
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    signInCalls++;
    await signInGate?.future;
    if (failure != null) throw AuthFailure(failure!);
  }

  @override
  Future<SignUpResult> signUpFirstAdmin({
    required String email,
    required String password,
  }) async {
    signUpCalls++;
    if (failure != null) throw AuthFailure(failure!);
    return signUpResult;
  }

  @override
  Future<void> signOut() async => signOutCalls++;
}

final _session = Session(
  accessToken: 'token',
  tokenType: 'bearer',
  user: const User(
    id: 'u1',
    appMetadata: {},
    userMetadata: {},
    aud: 'authenticated',
    createdAt: '2026-01-01',
  ),
);

Finder _field(String label) => find.widgetWithText(TextFormField, label);
Finder _button(String label) => find.widgetWithText(OutlinedButton, label);
Finder _link(String label) => find.widgetWithText(TextButton, label);

void main() {
  late FakeAuthRepository repo;
  late StreamController<Session?> sessions;

  setUp(() {
    repo = FakeAuthRepository();
    sessions = StreamController<Session?>();
  });

  Future<void> start(WidgetTester tester) async {
    // Tall screen so every button is visible without scrolling.
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null, // Riverpod 3 only: delete if using Riverpod 2
        overrides: [
          authRepositoryProvider.overrideWithValue(repo),
          authSessionProvider.overrideWith((ref) => sessions.stream),
        ],
        child: MaterialApp(
          home: AuthGate(
            signedInBuilder: (_) => const Scaffold(body: Text('DASHBOARD')),
          ),
        ),
      ),
    );
  }

  Future<void> startWith(WidgetTester tester, Session? session) async {
    sessions.add(session);
    await start(tester);
    await tester.pumpAndSettle();
  }

  group('Log In page', () {
    testWidgets('shows loading before the session is known', (tester) async {
      await start(tester);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('empty form shows validation errors', (tester) async {
      await startWith(tester, null);
      await tester.tap(_button('Log In'));
      await tester.pump();

      expect(find.text('Email is required'), findsOneWidget);
      expect(find.text('Password is required'), findsOneWidget);
      expect(repo.signInCalls, 0);
    });

    testWidgets('shows the failure message', (tester) async {
      repo.failure = 'Incorrect email or password.';
      await startWith(tester, null);
      await tester.enterText(_field('Email'), 'a@b.com');
      await tester.enterText(_field('Password'), 'wrong');
      await tester.tap(_button('Log In'));
      await tester.pumpAndSettle();

      expect(find.text('Incorrect email or password.'), findsOneWidget);
    });

    testWidgets('cannot be submitted twice while loading', (tester) async {
      repo.signInGate = Completer<void>();
      await startWith(tester, null);
      await tester.enterText(_field('Email'), 'a@b.com');
      await tester.enterText(_field('Password'), 'password1');
      await tester.tap(_button('Log In'));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(repo.signInCalls, 1);

      repo.signInGate!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('eye icon shows and hides the password', (tester) async {
      await startWith(tester, null);
      await tester.tap(find.byIcon(Icons.visibility_off));
      await tester.pump();
      expect(find.byIcon(Icons.visibility), findsOneWidget);

      await tester.tap(find.byIcon(Icons.visibility));
      await tester.pump();
      expect(find.byIcon(Icons.visibility_off), findsOneWidget);
    });

    testWidgets('can switch to Sign Up and back', (tester) async {
      await startWith(tester, null);
      await tester.tap(_link('Sign Up'));
      await tester.pumpAndSettle();
      expect(find.text('Create an account'), findsOneWidget);

      await tester.tap(_link('Log In'));
      await tester.pumpAndSettle();
      expect(find.text('Admin Log In'), findsOneWidget);
    });
  });

  group('Sign Up page', () {
    Future<void> fillAndSubmit(WidgetTester tester) async {
      await tester.enterText(_field('Email'), 'a@b.com');
      await tester.enterText(_field('Password'), 'password1');
      await tester.enterText(_field('Confirm password'), 'password1');
      await tester.tap(_button('Create Account'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('appears first when no admin exists', (tester) async {
      repo.exists = false;
      await startWith(tester, null);
      expect(find.text('First-time setup'), findsOneWidget);
      expect(find.text('Create Admin Account'), findsOneWidget);
    });

    testWidgets('rejects passwords that do not match', (tester) async {
      repo.exists = false;
      await startWith(tester, null);
      await tester.enterText(_field('Email'), 'a@b.com');
      await tester.enterText(_field('Password'), 'password1');
      await tester.enterText(_field('Confirm password'), 'password2');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(find.text('Passwords do not match'), findsOneWidget);
      expect(repo.signUpCalls, 0);
    });

    testWidgets('shows the failure message', (tester) async {
      repo
        ..exists = false
        ..failure = 'This email is already registered. Log in instead.';
      await startWith(tester, null);
      await fillAndSubmit(tester);

      expect(find.text(repo.failure!), findsOneWidget);
    });

    testWidgets('email confirmation dialog leads to Log In', (tester) async {
      repo.exists = false;
      await startWith(tester, null);
      await fillAndSubmit(tester);
      expect(find.text('Check your email'), findsOneWidget);

      await tester.tap(_button('Go to Log In'));
      await tester.pumpAndSettle();
      expect(find.text('Admin Log In'), findsOneWidget);
    });
  });

  group('AuthGate', () {
    testWidgets('server error can be retried', (tester) async {
      repo.failAdminExists = true;
      await startWith(tester, null);
      expect(find.text('Could not reach the server.'), findsOneWidget);

      repo.failAdminExists = false;
      await tester.tap(_button('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Admin Log In'), findsOneWidget);
    });

    testWidgets('session error falls back to Log In', (tester) async {
      sessions.addError(Exception('bad session'));
      await start(tester);
      await tester.pumpAndSettle();
      expect(find.text('Admin Log In'), findsOneWidget);
    });

    testWidgets('admin sees dashboard; logout closes screens', (tester) async {
      await startWith(tester, _session);
      expect(find.text('DASHBOARD'), findsOneWidget);

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('DETAILS')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('DETAILS'), findsOneWidget);

      sessions.add(null);
      await tester.pumpAndSettle();
      expect(find.text('DETAILS'), findsNothing);
      expect(find.text('Admin Log In'), findsOneWidget);
    });

    testWidgets('non-admin is blocked and can log out', (tester) async {
      repo.admin = false;
      await startWith(tester, _session);
      expect(find.textContaining('not an administrator'), findsOneWidget);
      expect(find.text('DASHBOARD'), findsNothing);

      await tester.tap(_button('Log out'));
      expect(repo.signOutCalls, 1);
    });

    testWidgets('admin check error can be retried', (tester) async {
      repo.failIsAdmin = true;
      await startWith(tester, _session);
      expect(find.text('Could not check your account.'), findsOneWidget);

      repo.failIsAdmin = false;
      await tester.tap(_button('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('DASHBOARD'), findsOneWidget);
    });
  });
}
