import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:housekeeping_management_system/features/authentication/data/auth.dart';
import 'package:housekeeping_management_system/features/authentication/providers/auth_provider.dart';
import 'package:housekeeping_management_system/features/authentication/presentation/screens/auth_ui.dart';

/* Admin Log In: email and password. When the login succeeds the auth
   session changes and AuthGate shows the dashboard, so there is no
   navigation code here*/
class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key, required this.onShowSignUp});

  /// Called when the admin taps "Sign Up". AuthGate switches the page.
  final VoidCallback onShowSignUp;

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _isLoading = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isLoading) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .signIn(email: _email.text, password: _password.text);
      // AuthGate takes over once the session exists.
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Housekeeping Management',
      header: const AuthHeader(
        icon: Icons.person_rounded,
        title: 'Welcome Back!',
        subtitle: 'Log in with your admin email and password.',
      ),
      card: AuthCard(
        formKey: _formKey,
        title: 'Admin Log In',
        children: [
          if (_error != null) ...[
            AuthNotice(message: _error!, isError: true),
            const SizedBox(height: 16),
          ],
          AuthTextField(
            controller: _email,
            label: 'Email',
            icon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            validator: validateEmail,
          ),
          const SizedBox(height: 16),
          AuthPasswordField(
            controller: _password,
            validator: validateLoginPassword,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submit(),
            autofillHints: const [AutofillHints.password],
          ),
          const SizedBox(height: 24),
          AuthSubmitButton(
            label: 'Log In',
            isLoading: _isLoading,
            onPressed: _submit,
          ),
          const SizedBox(height: 12),
          AuthSwitchLink(
            prompt: "Don't have an account?",
            actionLabel: 'Sign Up',
            onPressed: widget.onShowSignUp,
          ),
        ],
      ),
    );
  }
}
