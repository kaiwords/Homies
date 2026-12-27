import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/ui_kit.dart';
import 'signup.dart' show InviteHandoff;

/// Where someone goes once they've joined. A co-leaseholder skips property
/// setup: finishing it would replace the details of the house they just joined.
String afterJoiningRoute(String role) => role == 'leaseholder' ? '/app' : '/onboarding/tenant';

class AcceptInviteScreen extends StatefulWidget {
  final String code;
  const AcceptInviteScreen({super.key, required this.code});

  @override
  State<AcceptInviteScreen> createState() => _AcceptInviteScreenState();
}

class _AcceptInviteScreenState extends State<AcceptInviteScreen> {
  Future<InviteLookup>? _lookup;
  bool _accepting = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _lookup ??= HomiesScope.of(context).lookUpInvite(widget.code);
  }

  Future<void> _accept(HomiesState state, String role) async {
    setState(() {
      _accepting = true;
      _error = null;
    });
    final result = await state.joinHouseByCode(widget.code);
    if (!mounted) return;
    if (result.ok) {
      context.go(afterJoiningRoute(role));
      return;
    }
    setState(() {
      _accepting = false;
      _error = result.error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = HomiesScope.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: FadeSlideIn(
                child: HomiesCard(
                  child: FutureBuilder<InviteLookup>(
                    future: _lookup,
                    builder: (context, snap) {
                      final lookup = snap.data;
                      if (lookup == null) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            lookup.ok ? "You've been invited" : "We couldn't open that invite",
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 8),
                          if (lookup.ok)
                            ..._invite(state, lookup)
                          else ...[
                            Text(lookup.error!, style: const TextStyle(color: HomiesColors.textDim)),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              onPressed: () => setState(() {
                                _lookup = state.lookUpInvite(widget.code);
                              }),
                              child: const Text('Try again'),
                            ),
                            TextButton(
                              onPressed: () => context.go('/invite'),
                              child: const Text('Enter a different code'),
                            ),
                          ],
                          const SizedBox(height: 4),
                          TextButton(
                            onPressed: _accepting ? null : () => context.go('/'),
                            child: const Text('Back to home'),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _invite(HomiesState state, InviteLookup invite) {
    final signedIn = state.currentUser != null;
    return [
      Text(
        'Join the house as a ${invite.role == 'leaseholder' ? 'co-leaseholder' : 'tenant'}.',
        style: const TextStyle(color: HomiesColors.textDim),
      ),
      const SizedBox(height: 12),
      HomiesCard(
        color: HomiesColors.surface2,
        child: Column(
          children: [
            _row('Invite code', widget.code),
            if (invite.emailHint != null) ...[
              const SizedBox(height: 6),
              _row('Sent to', invite.emailHint!),
            ],
          ],
        ),
      ),
      if (invite.emailHint != null) Hint('Only the account with this email can use the invite: ${invite.emailHint}'),
      const SizedBox(height: 12),
      if (state.houseId != null)
        const Text(
          "You're already in a house. Leave it before joining another.",
          style: TextStyle(color: HomiesColors.textDim),
        )
      else if (signedIn) ...[
        ElevatedButton(
          onPressed: _accepting ? null : () => _accept(state, invite.role),
          child: _accepting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Join house'),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(_error!, style: const TextStyle(color: HomiesColors.danger)),
          ),
      ] else ...[
        ElevatedButton(
          onPressed: () => context.push(
            '/signup',
            extra: InviteHandoff(code: widget.code, role: invite.role, emailHint: invite.emailHint),
          ),
          child: const Text('Create account & join'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => context.push('/login?invite=${widget.code}'),
          child: const Text('I already have an account'),
        ),
      ],
    ];
  }

  Widget _row(String label, String value) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: HomiesColors.textDim, fontSize: 12)),
          const SizedBox(width: 12),
          Flexible(child: Text(value, textAlign: TextAlign.end)),
        ],
      );
}
