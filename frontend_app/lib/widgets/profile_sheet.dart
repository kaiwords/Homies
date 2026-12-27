import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../state/public_profile.dart';
import '../theme.dart';
import 'avatar.dart';
import 'lifestyle_fields.dart';
import 'ui_kit.dart';

/// Makes [child] open the profile of [userId] when tapped.
class ProfileTap extends StatelessWidget {
  final String userId;
  final Widget child;
  const ProfileTap({super.key, required this.userId, required this.child});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'View profile',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => showPersonProfile(context, userId),
          child: child,
        ),
      );
}

void showPersonProfile(BuildContext context, String userId) {
  final state = HomiesScope.of(context);
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => PersonProfileSheet(state: state, userId: userId),
  );
}

class PersonProfileSheet extends StatefulWidget {
  final HomiesState state;
  final String userId;
  const PersonProfileSheet({super.key, required this.state, required this.userId});

  @override
  State<PersonProfileSheet> createState() => _PersonProfileSheetState();
}

class _PersonProfileSheetState extends State<PersonProfileSheet> {
  late Future<PublicProfile?> _profile = _load();

  Future<PublicProfile?> _load() async {
    final viewer = widget.state.currentUser;
    final local = widget.state.findUser(widget.userId);
    // People in the same house already share details with each other: the
    // leaseholder always, other housemates through "Share lifestyle profile".
    if (viewer != null && local != null && (alwaysSeesProfile(viewer, local) || local.shareLifestyle)) {
      return PublicProfile.fromUser(local);
    }
    return widget.state.publicProfiles.load(widget.userId);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: FutureBuilder<PublicProfile?>(
            future: _profile,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snap.hasError) {
                return _Message(
                  icon: Icons.cloud_off_outlined,
                  text: "This profile couldn't be loaded.",
                  action: TextButton(
                    onPressed: () => setState(() => _profile = _load()),
                    child: const Text('Try again'),
                  ),
                );
              }
              final p = snap.data;
              if (p == null) {
                return const _Message(
                  icon: Icons.lock_outline,
                  text: 'This person keeps their profile private.',
                );
              }
              final l = p.lifestyle;
              final empty = l == null || l.toJson().values.every((v) => v == '');
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Avatar.lg(p.toUser()),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          p.name,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                        ),
                      ),
                      HomiesChip(
                        p.role == 'leaseholder' ? 'Leaseholder' : 'Tenant',
                        tone: p.role == 'leaseholder' ? ChipTone.accent : ChipTone.info,
                      ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(height: 1, color: HomiesColors.border),
                  ),
                  if (empty)
                    const Text(
                      "They haven't filled in their lifestyle answers yet.",
                      style: TextStyle(color: HomiesColors.textDim, fontSize: 13),
                    )
                  else
                    LifestyleSummary(lifestyle: l),
                ],
              );
            },
          ),
        ),
      );
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String text;
  final Widget? action;
  const _Message({required this.icon, required this.text, this.action});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: HomiesColors.textFaint, size: 28),
            const SizedBox(height: 10),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(color: HomiesColors.textDim)),
            ?action,
          ],
        ),
      );
}
