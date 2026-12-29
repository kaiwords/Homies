import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../state/models.dart';
import '../theme.dart';
import '../widgets/avatar.dart';
import '../widgets/lifestyle_fields.dart';
import '../widgets/safety.dart';
import '../widgets/ui_kit.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Lifestyle? _lifestyle;
  EmergencyContact? _emergency;
  bool _sharePhone = true;
  bool _shareEmail = true;
  bool _shareLifestyle = true;
  bool _init = false;
  // Whether people outside the house can see this profile. Null until the
  // server has told us, so the switch never shows a guess.
  bool? _visible;
  bool _visibleFailed = false;
  bool _saving = false;
  int _formVersion = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    final cu = HomiesScope.of(context).currentUser;
    _lifestyle = cu?.lifestyle?.copy() ?? Lifestyle();
    _emergency = cu?.emergency?.copy() ?? EmergencyContact();
    _sharePhone = cu?.sharePhone ?? true;
    _shareEmail = cu?.shareEmail ?? true;
    _shareLifestyle = cu?.shareLifestyle ?? true;
    _loadVisibility();
  }

  Future<void> _loadVisibility() async {
    final state = HomiesScope.of(context);
    final id = state.currentUser?.id;
    if (id == null) return;
    try {
      final mine = await state.publicProfiles.load(id);
      if (!mounted) return;
      setState(() {
        _visible = mine != null;
        // A new sign-in can arrive without the lifestyle answers; don't let
        // the next save blank out the public copy.
        if (state.currentUser?.lifestyle == null && mine?.lifestyle != null) {
          _lifestyle = mine!.lifestyle!.copy();
          _formVersion++;
        }
      });
    } catch (_) {
      if (mounted) setState(() => _visibleFailed = true);
    }
  }

  Future<void> _save(HomiesState state) async {
    final cu = state.currentUser;
    if (cu == null) return;
    if (refuseIfObjectionable(context, [_lifestyle?.about ?? '', _lifestyle?.occupation ?? ''])) {
      return;
    }
    state.mutate(() {
      cu.lifestyle = _lifestyle;
      cu.emergency = _emergency;
      cu.sharePhone = _sharePhone;
      cu.shareEmail = _shareEmail;
      cu.shareLifestyle = _shareLifestyle;
    });
    var message = 'Profile saved';
    final visible = _visible;
    if (visible != null) {
      setState(() => _saving = true);
      try {
        await state.publicProfiles.setVisible(cu, visible);
      } catch (_) {
        message =
            "Profile saved, but who can see it couldn't be updated. Try again.";
        _visible = null;
        _visibleFailed = true;
      }
      if (!mounted) return;
      setState(() => _saving = false);
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final state = HomiesScope.of(context);
    final cu = state.currentUser!;
    final complete =
        (_lifestyle?.isComplete ?? false) && (_emergency?.isComplete ?? false);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
        child: FadeSlideIn(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PageHead(
                title: 'Your profile',
                subtitle:
                    'Lifestyle answers and an emergency contact — everyone fills these in.',
              ),
              HomiesCard(
                child: Row(
                  children: [
                    Avatar.lg(cu),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            cu.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            '${cu.email}${cu.phone.isNotEmpty ? ' · ${cu.phone}' : ''}',
                            style: const TextStyle(
                              color: HomiesColors.textDim,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    HomiesChip(
                      complete ? 'Complete' : 'Incomplete',
                      tone: complete ? ChipTone.ok : ChipTone.warn,
                    ),
                  ],
                ),
              ),
              if (!complete)
                const InfoBanner(
                  icon: Icons.info_outline,
                  text:
                      'Answer the required lifestyle questions and add an emergency contact to complete your profile.',
                ),
              HomiesCard(
                child: LifestyleEmergencyForm(
                  key: ValueKey(_formVersion),
                  lifestyle: _lifestyle,
                  emergency: _emergency,
                  onChanged: (l, e) {
                    _lifestyle = l;
                    _emergency = e;
                    setState(() {});
                  },
                ),
              ),
              HomiesCard(
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Privacy',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.only(top: 2, bottom: 6),
                        child: Text(
                          'Your leaseholder and admin always see everything. Housemates always see your emergency contact.',
                          style: TextStyle(
                            color: HomiesColors.textDim,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _visible ?? false,
                        onChanged: _visible == null || _saving
                            ? null
                            : (v) => setState(() => _visible = v),
                        activeThumbColor: HomiesColors.accent,
                        title: const Text(
                          'Show my profile on room and housemate ads',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          _visibleFailed
                              ? "This setting couldn't be checked."
                              : switch (_visible) {
                                  null => 'Checking…',
                                  true =>
                                    'People outside your house can open it from an ad or its chat: name, role, intro and lifestyle answers, except recreational drugs. Never your contact details, emergency contact or documents.',
                                  false =>
                                    'Hidden from people outside your house.',
                                },
                          style: const TextStyle(
                            color: HomiesColors.textDim,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      if (_visibleFailed)
                        TextButton(
                          onPressed: () {
                            setState(() => _visibleFailed = false);
                            _loadVisibility();
                          },
                          child: const Text('Try again'),
                        ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _sharePhone,
                        onChanged: (v) => setState(() => _sharePhone = v),
                        activeThumbColor: HomiesColors.accent,
                        title: const Text(
                          'Share phone number',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          _sharePhone
                              ? 'Housemates can see your phone number.'
                              : 'Phone hidden from housemates.',
                          style: const TextStyle(
                            color: HomiesColors.textDim,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _shareEmail,
                        onChanged: (v) => setState(() => _shareEmail = v),
                        activeThumbColor: HomiesColors.accent,
                        title: const Text(
                          'Share email address',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          _shareEmail
                              ? 'Housemates can see your email.'
                              : 'Email hidden from housemates.',
                          style: const TextStyle(
                            color: HomiesColors.textDim,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _shareLifestyle,
                        onChanged: (v) => setState(() => _shareLifestyle = v),
                        activeThumbColor: HomiesColors.accent,
                        title: const Text(
                          'Share lifestyle profile',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          _shareLifestyle
                              ? 'Housemates can see your lifestyle answers.'
                              : 'Lifestyle profile hidden from housemates.',
                          style: const TextStyle(
                            color: HomiesColors.textDim,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (cu.role == 'tenant') _LeaseholderRefCard(),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: _saving ? null : () => _save(state),
                child: const Text('Save profile'),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _LeaseholderRefCard extends StatefulWidget {
  const _LeaseholderRefCard();
  @override
  State<_LeaseholderRefCard> createState() => _LeaseholderRefCardState();
}

class _LeaseholderRefCardState extends State<_LeaseholderRefCard> {
  bool _editing = false;
  String? _selectedId;

  @override
  Widget build(BuildContext context) {
    final state = HomiesScope.of(context);
    final cu = state.currentUser!;
    final leaseholders = state.users
        .where((u) => u.role == 'leaseholder')
        .toList();
    final current = cu.leaseholderUserId != null
        ? state.findUser(cu.leaseholderUserId!)
        : null;

    return HomiesCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.person_pin_outlined,
                size: 18,
                color: HomiesColors.accent,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Your leaseholder',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
              TextButton(
                onPressed: () => setState(() {
                  _editing = !_editing;
                  _selectedId = cu.leaseholderUserId;
                }),
                child: Text(_editing ? 'Cancel' : 'Edit'),
              ),
            ],
          ),
          const Text(
            'Other leaseholders can request your performance reference directly from your leaseholder.',
            style: TextStyle(color: HomiesColors.textDim, fontSize: 12),
          ),
          const SizedBox(height: 10),
          if (!_editing) ...[
            if (current != null)
              Row(
                children: [
                  Avatar.sm(current),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      current.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const HomiesChip('Linked', tone: ChipTone.ok),
                ],
              )
            else
              const Text(
                'Not set — tap Edit to link your leaseholder.',
                style: TextStyle(color: HomiesColors.textFaint, fontSize: 13),
              ),
          ] else ...[
            for (final l in leaseholders)
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => setState(() => _selectedId = l.id),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Icon(
                        _selectedId == l.id
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        size: 20,
                        color: _selectedId == l.id
                            ? HomiesColors.accent
                            : HomiesColors.textFaint,
                      ),
                      const SizedBox(width: 10),
                      Avatar.sm(l),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l.name,
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: () {
                state.mutate(() {
                  cu.leaseholderUserId = _selectedId;
                  cu.leaseholderName = _selectedId != null
                      ? state.findUser(_selectedId!)?.name
                      : null;
                });
                setState(() => _editing = false);
              },
              child: const Text('Save'),
            ),
          ],
        ],
      ),
    );
  }
}
