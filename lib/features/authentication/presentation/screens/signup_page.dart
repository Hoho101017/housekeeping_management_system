import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:housekeeping_management_system/features/authentication/data/auth.dart';
import 'package:housekeeping_management_system/features/authentication/providers/auth_provider.dart';
import 'package:housekeeping_management_system/features/authentication/presentation/screens/auth_ui.dart';

class SignUpPage extends ConsumerStatefulWidget {
  const SignUpPage({
    super.key,
    required this.adminExists,
    required this.onShowLogin,
  });

  // true when an admin account already exists
  final bool adminExists;

  // Called when the user taps "Log In". AuthGate switches the page.
  final VoidCallback onShowLogin;

  @override
  ConsumerState<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends ConsumerState<SignUpPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _isLoading = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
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
      final result = await ref
          .read(authRepositoryProvider)
          .signUpFirstAdmin(email: _email.text, password: _password.text);
      if (!mounted) return;

      if (result == SignUpResult.needsEmailConfirmation) {
        await _showConfirmEmailDialog();
        if (!mounted) return;
        // Continue on the Log In page.
        widget.onShowLogin();
        ref.invalidate(adminExistsProvider);
      }
      // SignUpResult.signedIn: AuthGate shows the dashboard by itself.
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showConfirmEmailDialog() {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: authGold, width: 2),
        ),
        title: const Text(
          'Check your email',
          style: TextStyle(fontWeight: FontWeight.bold, color: authNavyBlue),
        ),
        content: Text(
          'We sent a confirmation link to ${_email.text.trim()}. '
          'Confirm your email, then log in.',
          style: const TextStyle(color: authNavyBlue),
        ),
        actions: [
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: authNavyBlue,
              side: const BorderSide(color: authGold, width: 2),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(
              'Go to Log In',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Housekeeping Management',
      header: AuthHeader(
        icon: Icons.person_add_alt_1_rounded,
        title: widget.adminExists ? 'Create an account' : 'First-time setup',
        subtitle: widget.adminExists
            ? 'Sign up with your email and a password.'
            : 'This account will be the administrator.',
      ),
      card: AuthCard(
        formKey: _formKey,
        title: widget.adminExists ? 'Sign Up' : 'Create Admin Account',
        children: [
          AuthNotice(
            message: widget.adminExists
                ? 'An admin account already exists. A new account can only '
                      'open the dashboard after an admin approves it.'
                : 'No admin account exists yet. This first account will be '
                      'the administrator.',
          ),
          const SizedBox(height: 16),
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
            validator: validateNewPassword,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
          ),
          const SizedBox(height: 16),
          AuthPasswordField(
            controller: _confirm,
            label: 'Confirm password',
            validator: (value) =>
                validateConfirmPassword(value, _password.text),
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 24),
          AuthSubmitButton(
            label: 'Create Account',
            isLoading: _isLoading,
            onPressed: _submit,
          ),
          const SizedBox(height: 12),
          AuthSwitchLink(
            prompt: 'Already have an account?',
            actionLabel: 'Log In',
            onPressed: widget.onShowLogin,
          ),
        ],
      ),
    );
  }
}
