import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../util/admin_api.dart';
import '../widgets/safety.dart';
import '../widgets/ui_kit.dart';
import 'accept_invite.dart' show afterJoiningRoute;
import 'browser_profile_prompt.dart';

class InviteHandoff {
  final String code;
  final String role;
  final String? emailHint;
  const InviteHandoff({required this.code, required this.role, this.emailHint});
}

class SignupScreen extends StatefulWidget {
  final InviteHandoff? invite;
  final bool emailCode;
  const SignupScreen({super.key, this.invite, this.emailCode = signupEmailCodeEnabled});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  late String _step;
  String? _role;
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  bool _submitting = false;
  bool _agreed = false;
  Timer? _resendTimer;
  int _resendIn = 0;

  @override
  void initState() {
    super.initState();
    if (widget.invite != null) {
      _step = 'details';
      _role = widget.invite!.role;
    } else {
      _step = 'role';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passCtrl.dispose();
    _codeCtrl.dispose();
    _resendTimer?.cancel();
    super.dispose();
  }

  Future<void> _submitDetails(HomiesState state) async {
    final email = _emailCtrl.text.trim();
    final password = _passCtrl.text;

    if (email.isEmpty || password.isEmpty) {
      _showError('Email and password are required.');
      return;
    }
    if (password.length < 6) {
      _showError('Password must be at least 6 characters.');
      return;
    }
    if (refuseIfObjectionable(context, [_nameCtrl.text])) return;
    if (!_agreed) {
      _showError('Tick the box to agree to the terms first.');
      return;
    }

    if (widget.emailCode) {
      await _sendCode(state);
    } else {
      await _createAccount(state);
    }
  }

  Future<void> _sendCode(HomiesState state) async {
    setState(() => _submitting = true);
    final result = await state.requestSignUpCode(_emailCtrl.text.trim());
    if (!mounted) return;
    setState(() => _submitting = false);
    if (!result.ok) {
      _showError(result.error ?? "Couldn't send the code.");
      return;
    }
    _codeCtrl.clear();
    _startResendCountdown();
    setState(() => _step = 'code');
  }

  void _startResendCountdown() {
    _resendTimer?.cancel();
    _resendIn = 60;
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      setState(() => _resendIn--);
      if (_resendIn <= 0) t.cancel();
    });
  }

  Future<void> _submitCode(HomiesState state) async {
    if (_submitting) return;
    if (_codeCtrl.text.length != 6) {
      _showError('Enter the 6-digit code from the email.');
      return;
    }
    await _createAccount(state);
  }

  Future<void> _createAccount(HomiesState state) async {
    // A leaseholder who sets up a property is a member straight away. Someone
    // with an invite becomes one when the server accepts it below. Until then
    // they are a "browser" who can only see the marketplace.
    final invite = widget.invite;
    final isMember = invite == null && _role == 'leaseholder';

    setState(() => _submitting = true);
    final email = _emailCtrl.text.trim();
    final password = _passCtrl.text;
    final name = _nameCtrl.text.trim();
    final role = _role ?? 'tenant';
    final phone = _phoneCtrl.text.trim();
    final result = widget.emailCode
        ? await state.completeSignUp(
            email: email,
            code: _codeCtrl.text,
            password: password,
            name: name,
            role: role,
            phone: phone,
            member: isMember,
          )
        : await state.signUpWithEmail(
            email: email,
            password: password,
            name: name,
            role: role,
            phone: phone,
            member: isMember,
          );
    if (!mounted) return;
    setState(() => _submitting = false);

    if (!result.ok) {
      _showError(result.error ?? 'Sign-up failed.');
      return;
    }

    if (invite != null) {
      final joined = await state.joinHouseByCode(invite.code);
      if (!mounted) return;
      if (joined.ok) {
        context.go(afterJoiningRoute(invite.role));
      } else {
        // The account exists now, so carry on from the invite page.
        _showError('Your account is ready, but joining the house failed. ${joined.error}');
        context.go('/invite/${invite.code}');
      }
      return;
    }
    if (!isMember) {
      // Browsers skip house onboarding, but get a quick (skippable) prompt
      // to fill in their profile before landing in the marketplace — it's
      // what leaseholders see when this person later applies for a room.
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const BrowserProfilePromptScreen()),
      );
      if (!mounted) return;
      context.go('/app/listings');
      return;
    }
    context.go('/onboarding/leaseholder');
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
            constraints: const BoxConstraints(maxWidth: 460),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
              child: FadeSlideIn(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: switch (_step) {
                    'role' => _roleView(),
                    'code' => _codeView(state),
                    _ => _detailsView(state),
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _roleView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AuthTitle('Create account'),
        const SizedBox(height: 6),
        const Text(
          "First — what's your role in the property?",
          style: TextStyle(color: HomiesColors.textDim, fontSize: 15.5, height: 1.45),
        ),
        const SizedBox(height: 24),
        _RoleCard(
          icon: Icons.key_outlined,
          title: 'Leaseholder',
          body:
              "I hold the lease (alone or with co-leaseholders). I'll set up the property, invite tenants, and manage bond, bills, and rules.",
          onTap: () => setState(() {
            _role = 'leaseholder';
            _step = 'details';
          }),
        ),
        const SizedBox(height: 10),
        _RoleCard(
          icon: Icons.chair_outlined,
          title: 'Looking for a room',
          body:
              "Browse rooms and message leaseholders. You'll get full house access once a leaseholder invites you in.",
          onTap: () => setState(() {
            _role = 'tenant';
            _step = 'details';
          }),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => context.push('/login'),
          child: const Text('Already have an account? Sign in'),
        ),
        TextButton(
          onPressed: () => context.push('/invite'),
          child: const Text('Have an invite code?'),
        ),
        TextButton(onPressed: () => context.go('/'), child: const Text('Back')),
      ],
    );
  }

  Widget _codeView(HomiesState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AuthTitle('Check your email'),
        const SizedBox(height: 6),
        Text(
          'We sent a 6-digit code to ${_emailCtrl.text.trim()}. Enter it to finish creating your account.',
          style: const TextStyle(color: HomiesColors.textDim, fontSize: 15.5, height: 1.45),
        ),
        const SizedBox(height: 20),
        const FieldLabel('Code'),
        TextField(
          controller: _codeCtrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600, letterSpacing: 8),
          onSubmitted: (_) => _submitCode(state),
        ),
        const Hint("The code lasts 10 minutes. Can't see it? Check your spam folder."),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: _submitting ? null : () => _submitCode(state),
          child: _submitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Create account →'),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _submitting || _resendIn > 0 ? null : () => _sendCode(state),
          child: Text(_resendIn > 0 ? 'Send a new code in ${_resendIn}s' : 'Send a new code'),
        ),
        TextButton(
          onPressed: _submitting ? null : () => setState(() => _step = 'details'),
          child: const Text('← Change details'),
        ),
      ],
    );
  }

  Widget _detailsView(HomiesState state) {
    final invite = widget.invite;
    final isBrowser = invite == null && _role == 'tenant';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AuthTitle(
          isBrowser
              ? 'Create your account'
              : '${_role == 'leaseholder' ? 'Leaseholder' : 'Tenant'} signup',
        ),
        const SizedBox(height: 6),
        Text(
          isBrowser
              ? 'Browse rooms and message leaseholders straight away. A leaseholder can invite you into their house anytime.'
              : invite != null
              ? "Create your account and you'll join the house."
              : "Create your account. You'll add property and lease details next.",
          style: const TextStyle(color: HomiesColors.textDim, fontSize: 15.5, height: 1.45),
        ),
        if (invite != null) ...[
          const SizedBox(height: 10),
          HomiesCard(
            color: HomiesColors.surface2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Joining by invite',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    color: HomiesColors.textDim,
                  ),
                ),
                Text(
                  'Code ${invite.code} · as a ${invite.role == 'leaseholder' ? 'co-leaseholder' : 'tenant'}',
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        const FieldLabel('Full name'),
        TextField(controller: _nameCtrl),
        const SizedBox(height: 12),
        const FieldLabel('Email'),
        TextField(
          controller: _emailCtrl,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(hintText: 'you@example.com'),
        ),
        if (invite?.emailHint != null)
          Hint('Use the email the invite was sent to: ${invite!.emailHint}'),
        const SizedBox(height: 12),
        const FieldLabel('Mobile number (optional)'),
        TextField(
          controller: _phoneCtrl,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(hintText: '+61 4XX XXX XXX'),
        ),
        const SizedBox(height: 12),
        const FieldLabel('Password'),
        TextField(controller: _passCtrl, obscureText: true),
        const Hint('At least 6 characters.'),
        const SizedBox(height: 10),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _agreed,
          onChanged: _submitting
              ? null
              : (v) => setState(() => _agreed = v ?? false),
          title: const Text(
            "I'm 18 or older and I agree to the Terms and the Privacy Policy. Abusive content and behaviour aren't allowed, and can get an account removed.",
            style: TextStyle(fontSize: 13, height: 1.4),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            invite != null
                ? TextButton(
                    onPressed: () => context.go('/'),
                    child: const Text('← Back'),
                  )
                : TextButton(
                    onPressed: _submitting
                        ? null
                        : () => setState(() => _step = 'role'),
                    child: const Text('← Change role'),
                  ),
            ElevatedButton(
              onPressed: _submitting ? null : () => _submitDetails(state),
              child: _submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(widget.emailCode ? 'Continue →' : 'Create account →'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Center(
          child: TextButton(
            onPressed: () => context.push('/legal'),
            child: const Text(
              'Read the Privacy Policy & Terms',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: HomiesColors.textDim),
            ),
          ),
        ),
      ],
    );
  }
}

class _RoleCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final VoidCallback? onTap;
  const _RoleCard({
    required this.icon,
    required this.title,
    required this.body,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    return Opacity(
      opacity: disabled ? 0.6 : 1,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            border: Border.all(color: HomiesColors.border),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 24, color: HomiesColors.accentStrong),
              const SizedBox(height: 6),
              Row(
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                  if (disabled) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: HomiesColors.surface2,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'invite only',
                        style: TextStyle(
                          fontSize: 10,
                          color: HomiesColors.textDim,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              Text(
                body,
                style: const TextStyle(
                  color: HomiesColors.textDim,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
