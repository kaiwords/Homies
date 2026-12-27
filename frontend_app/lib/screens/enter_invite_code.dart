import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme.dart';
import '../util/invite_code.dart';
import '../widgets/ui_kit.dart';

class EnterInviteCodeScreen extends StatefulWidget {
  const EnterInviteCodeScreen({super.key});

  @override
  State<EnterInviteCodeScreen> createState() => _EnterInviteCodeScreenState();
}

class _EnterInviteCodeScreenState extends State<EnterInviteCodeScreen> {
  final _ctrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final code = normalizeInviteCode(_ctrl.text);
    if (code == null) {
      setState(() => _error = "That doesn't look like an invite code. It looks like K7QM-2XRD.");
      return;
    }
    context.push('/invite/$code');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AuthTitle('Enter your invite code'),
                  const SizedBox(height: 6),
                  const Text(
                    "It's in the message your leaseholder sent you.",
                    style: TextStyle(color: HomiesColors.textDim, fontSize: 15.5, height: 1.45),
                  ),
                  const SizedBox(height: 24),
                  const FieldLabel('Invite code'),
                  TextField(
                    controller: _ctrl,
                    autofocus: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    textCapitalization: TextCapitalization.characters,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600, letterSpacing: 3),
                    decoration: InputDecoration(
                      hintText: 'XXXX-XXXX',
                      errorText: _error,
                      errorMaxLines: 3,
                    ),
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                    onSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(onPressed: _submit, child: const Text('Continue')),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => context.canPop() ? context.pop() : context.go('/'),
                    child: const Text('Back'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
