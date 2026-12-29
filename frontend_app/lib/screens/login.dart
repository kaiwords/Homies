import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/ui_kit.dart';

class LoginScreen extends StatefulWidget {
  /// Set when signing in to accept an invite, which we return to afterwards.
  final String? inviteCode;
  const LoginScreen({super.key, this.inviteCode});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit(HomiesState state) async {
    final email = _emailCtrl.text.trim();
    final password = _passCtrl.text;
    if (email.isEmpty || password.isEmpty) {
      _showError('Email and password are required.');
      return;
    }
    setState(() => _submitting = true);
    final result = await state.signInWithEmail(
      email: email,
      password: password,
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (!result.ok) {
      _showError(result.error ?? 'Sign-in failed.');
      return;
    }
    final code = widget.inviteCode;
    context.go(code == null ? '/app' : '/invite/$code');
  }

  Future<void> _resetPassword(HomiesState state) async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty) {
      _showError('Type your email above first, then tap Forgot password.');
      return;
    }
    setState(() => _submitting = true);
    final result = await state.sendPasswordReset(email);
    if (!mounted) return;
    setState(() => _submitting = false);
    _showError(
      result.ok
          ? 'If $email has an account, a link to choose a new password is on its way. Check your spam folder too.'
          : result.error!,
    );
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final state = HomiesScope.of(context);
    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
              child: FadeSlideIn(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const AuthTitle('Sign in'),
                      const SizedBox(height: 6),
                      const Text(
                        'Welcome back.',
                        style: TextStyle(color: HomiesColors.textDim, fontSize: 15.5, height: 1.45),
                      ),
                      const SizedBox(height: 28),
                      const FieldLabel('Email'),
                      TextField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          hintText: 'you@example.com',
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 12),
                      const FieldLabel('Password'),
                      TextField(
                        controller: _passCtrl,
                        obscureText: true,
                        onSubmitted: (_) => _submit(state),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _submitting ? null : () => _resetPassword(state),
                          child: const Text('Forgot password?'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: _submitting ? null : () => _submit(state),
                        child: _submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Sign in'),
                      ),
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: () => context.push('/signup'),
                        child: const Text('New here? Create an account'),
                      ),
                      TextButton(
                        onPressed: () => context.go('/'),
                        child: const Text('Back'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
