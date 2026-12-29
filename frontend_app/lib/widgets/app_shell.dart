import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../services/notification_service.dart';
import '../state/app_state.dart';
import '../state/models.dart';
import '../theme.dart';
import '../util/contact.dart';
import 'avatar.dart';
import 'ui_kit.dart';

class NavSection {
  final String path;
  final String label;
  final IconData icon;
  final String group;
  final bool leaseholderOnly;
  const NavSection(this.path, this.label, this.icon, this.group, {this.leaseholderOnly = false});
}

// Priority order: highest-use features first within each group.
const navSections = <NavSection>[
  // ── Core — daily use, no group label ─────────────────────────────────
  NavSection('/app',            'Dashboard',   Icons.home_outlined,                   'core'),
  NavSection('/app/finance',    'Finance',     Icons.account_balance_wallet_outlined,  'core'),
  NavSection('/app/bills',      'Bills',       Icons.receipt_long_outlined,            'core'),
  NavSection('/app/cleaning',   'Cleaning',    Icons.cleaning_services_outlined,       'core'),

  // ── My house ─────────────────────────────────────────────────────────────────
  NavSection('/app/housemates',   'Housemates',           Icons.people_outline,           'house'),
  NavSection('/app/property',     'Property & lease',     Icons.description_outlined,     'house'),
  NavSection('/app/rules',        'House rules',          Icons.gavel_outlined,           'house'),
  NavSection('/app/calendar',     'Calendar',             Icons.calendar_month_outlined,  'house'),
  NavSection('/app/maintenance',  'Maintenance contacts', Icons.contact_phone_outlined,   'house'),

  // ── Money ─────────────────────────────────────────────────────────────────────
  NavSection('/app/rent',          'Rent',          Icons.home_work_outlined,      'money'),
  NavSection('/app/subscriptions', 'Subscriptions', Icons.subscriptions_outlined,  'money'),
  NavSection('/app/groceries',     'Groceries',     Icons.shopping_cart_outlined,   'money'),
  NavSection('/app/necessities',   'Necessities',   Icons.soap_outlined,            'money'),

  // ── Activities ────────────────────────────────────────────────────────────────
  NavSection('/app/parties',    'Parties',      Icons.celebration_outlined, 'activities'),
  NavSection('/app/issues',     'House issues', Icons.build_outlined,       'activities'),
  NavSection('/app/complaints', 'Complaints',   Icons.flag_outlined,        'activities'),

  // ── Community ─────────────────────────────────────────────────────────────────
  NavSection('/app/listings',    'Rooms & housemates', Icons.storefront_outlined,           'marketplace'),

  // ── Account ───────────────────────────────────────────────────────────────────
  NavSection('/app/profile',      'Your profile',     Icons.badge_outlined,      'account'),
  NavSection('/app/performance',  'Tenant performance', Icons.insights_outlined,  'account', leaseholderOnly: true),
  NavSection('/app/leaving',      'Leaving',          Icons.logout_outlined,     'account'),
];

const _drawerGroups = ['core', 'house', 'money', 'activities', 'marketplace', 'account'];

const groupLabels = {
  'core':        '',             // no label — top-level items need no heading
  'house':       'My house',
  'money':       'Money',
  'activities':  'Activities',
  'marketplace': 'Community',
  'account':     'Account',
};

const bottomNavPaths = ['/app', '/app/finance'];

class AppShell extends StatefulWidget {
  final Widget child;
  final String currentLocation;
  const AppShell({super.key, required this.child, required this.currentLocation});

  @override
  State<AppShell> createState() => _AppShellState();
}

// `HomiesState.mutate()` calls notifyListeners() on every mutation app-wide
// (bills, chores, messages, etc.). Using `HomiesScope.of(context)` here would
// subscribe this whole chrome (app bar, drawer, bottom nav) to *all* of that
// via InheritedNotifier, forcing a full rebuild on every unrelated change.
//
// Instead — same discipline as `_AuthRefreshNotifier` in router.dart — we
// read the notifier without subscribing to the InheritedWidget (so no
// automatic rebuild), hand-roll a listener, and only setState() when one of
// the specific values this chrome actually displays changes.
class _AppShellState extends State<AppShell> {
  HomiesState? _state;

  User? _user;
  String? _userId;
  bool _userMember = false;
  String _userRole = '';
  String _propertyAddress = '';
  int _propertyBedrooms = 0;
  int _activeCount = 0;
  int _pendingComplaints = 0;
  int _pendingTasks = 0;
  int _notifCount = 0;
  int _unreadAppNotifs = 0;

  // The /app/* routes are flat siblings (each navigation replaces the page),
  // so there's no navigator stack to pop. Remember where the user came from
  // so the back button can return there, falling back to Home.
  final List<String> _history = [];
  bool _goingBack = false;

  @override
  void didUpdateWidget(AppShell old) {
    super.didUpdateWidget(old);
    if (old.currentLocation == widget.currentLocation) return;
    if (_goingBack) {
      _goingBack = false;
    } else {
      _history.add(old.currentLocation);
      if (_history.length > 30) _history.removeAt(0);
    }
  }

  void _goBack() {
    var prev = '/app';
    while (_history.isNotEmpty) {
      final p = _history.removeLast();
      if (p != widget.currentLocation) {
        prev = p;
        break;
      }
    }
    _goingBack = true;
    context.go(prev);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final element = context.getElementForInheritedWidgetOfExactType<HomiesScope>();
    final newState = (element?.widget as HomiesScope?)?.notifier;
    if (newState != _state) {
      _state?.removeListener(_handleStateChanged);
      _state = newState;
      _state?.addListener(_handleStateChanged);
      _recomputeChrome();
    }
  }

  @override
  void dispose() {
    _state?.removeListener(_handleStateChanged);
    super.dispose();
  }

  void _handleStateChanged() => _recomputeChrome();

  void _recomputeChrome() {
    final state = _state;
    if (state == null) return;
    final user = state.currentUser;

    if (user == null) {
      if (_user != null || _userId != null) {
        setState(() {
          _user = null;
          _userId = null;
        });
      }
      return;
    }

    final activeCount = state.activeHousemates.length;
    final pendingComplaints = state.complaints.where((c) => c.status == 'open').length;
    final pendingTasks = state.cleaningTasks.where((t) => !t.done && (t.excuse == null || t.excuse!.isEmpty)).length;
    final uid = user.id;
    final now = DateTime.now();
    final upcomingBills = state.bills.where((b) {
      if (b.paidBy[uid] == true) return false;
      final due = DateTime.tryParse(b.dueDate);
      if (due == null) return false;
      return due.isAfter(now.subtract(const Duration(days: 1))) &&
          due.isBefore(now.add(const Duration(days: 8)));
    }).length;
    final notifCount = pendingTasks + upcomingBills;
    final unreadAppNotifs = state.appNotifications.where((n) => n.forUserId == uid && !n.isRead).length;
    final address = state.property.address;
    final bedrooms = state.property.bedrooms;

    final unchanged = uid == _userId &&
        user.member == _userMember &&
        user.role == _userRole &&
        activeCount == _activeCount &&
        pendingComplaints == _pendingComplaints &&
        pendingTasks == _pendingTasks &&
        notifCount == _notifCount &&
        unreadAppNotifs == _unreadAppNotifs &&
        address == _propertyAddress &&
        bedrooms == _propertyBedrooms;
    if (unchanged) return;

    setState(() {
      _user = user;
      _userId = uid;
      _userMember = user.member;
      _userRole = user.role;
      _activeCount = activeCount;
      _pendingComplaints = pendingComplaints;
      _pendingTasks = pendingTasks;
      _notifCount = notifCount;
      _unreadAppNotifs = unreadAppNotifs;
      _propertyAddress = address;
      _propertyBedrooms = bedrooms;
    });
  }

  int get _bottomIndex {
    final currentLocation = widget.currentLocation;
    for (var i = 0; i < bottomNavPaths.length; i++) {
      if (currentLocation == bottomNavPaths[i]) return i;
    }
    if (currentLocation.startsWith('/app/finance')) return 1;
    if (currentLocation.startsWith('/app/bills')) return 1;
    if (currentLocation.startsWith('/app/rent')) return 1;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final user = _user;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!user.member) {
      return _MarketplaceOnlyShell(user: user, child: widget.child);
    }

    final activeCount = _activeCount;
    final pendingComplaints = _pendingComplaints;
    final pendingTasks = _pendingTasks;
    final notifCount = _notifCount;
    final unreadAppNotifs = _unreadAppNotifs;

    // Address + notification bell + settings gear + hamburger belong on the
    // home dashboard and Finance (both act as "home base" screens users
    // land on and expect full chrome from).
    final currentLocation = widget.currentLocation;
    final showFullChrome = currentLocation == '/app' || currentLocation == '/app/finance';
    // Every other screen (Settings, Bills, Cleaning, ...) renders
    // its own header inside its own SafeArea — a Scaffold AppBar above it
    // would just be an empty strip pushing that header down with a gap none
    // of them are designed for, so it's dropped entirely rather than left
    // collapsed to a bare hairline.
    final noAppBar = !showFullChrome;

    return Scaffold(
      appBar: noAppBar
          ? null
          : AppBar(
        // The drawer button (hamburger) only belongs on screens with full
        // chrome — every other screen is reached via the drawer itself or
        // the bottom nav, so a hamburger floating above an unrelated screen
        // just invites a confusing "where does this go" tap.
        automaticallyImplyLeading: showFullChrome,
        title: showFullChrome
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _propertyAddress,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: HomiesColors.text),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '$_propertyBedrooms-bed · $activeCount living here',
                    style: const TextStyle(fontSize: 11, color: HomiesColors.textFaint),
                  ),
                ],
              )
            : null,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: HomiesColors.border),
        ),
        actions: !showFullChrome
            ? const []
            : [
                // Notification bell with activity badge
                Stack(
                  alignment: Alignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.notifications_outlined),
                      tooltip: 'Notifications',
                      onPressed: () => context.go('/app/notifications'),
                    ),
                    if (notifCount > 0)
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Container(
                          width: 16,
                          height: 16,
                          decoration: BoxDecoration(
                            color: HomiesColors.accent,
                            shape: BoxShape.circle,
                            border: Border.all(color: HomiesColors.surface, width: 1.5),
                          ),
                          child: Center(
                            child: Text(
                              '$notifCount',
                              style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),

                // Settings gear with unread-app-notif dot
                Padding(
                  padding: const EdgeInsets.only(right: 10, left: 0),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.settings_outlined),
                        tooltip: 'Settings',
                        onPressed: () => context.go('/app/settings'),
                      ),
                      if (unreadAppNotifs > 0)
                        Positioned(
                          top: 10,
                          right: 10,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: HomiesColors.accent,
                              shape: BoxShape.circle,
                              border: Border.all(color: HomiesColors.surface, width: 1),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
      ),

      drawer: Drawer(
        backgroundColor: HomiesColors.surface,
        width: 272,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Logo header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Row(children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: HomiesColors.accent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(Icons.home_rounded, color: Colors.white, size: 16),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'Leasely',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17, color: HomiesColors.text, letterSpacing: -0.3),
                  ),
                ]),
              ),
              Container(height: 1, color: HomiesColors.border),

              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(8, 6, 8, 16),
                  children: [
                    for (final group in _drawerGroups) ...[
                      if (groupLabels[group]!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 16, 12, 5),
                          child: Text(
                            groupLabels[group]!.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 10,
                              color: HomiesColors.textFaint,
                              letterSpacing: 1.0,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      for (final s in navSections.where((n) =>
                          n.group == group && (user.role == 'leaseholder' || !n.leaseholderOnly)))
                        _DrawerItem(
                          section: s,
                          active: widget.currentLocation == s.path,
                          badge: s.path == '/app/complaints' && pendingComplaints > 0
                              ? pendingComplaints
                              : s.path == '/app/cleaning' && pendingTasks > 0
                                  ? pendingTasks
                                  : null,
                        ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),

      // `child` is go_router's ShellRoute Navigator (owns _appShellNavigatorKey).
      // Don't re-wrap it in a keyed AnimatedSwitcher: that put two transition
      // systems on the same GlobalKey'd subtree and caused the old screen's
      // last frame to linger onscreen during navigation.
      body: noAppBar
          // Builder: read the Scaffold body's MediaQuery (which already
          // accounts for the bottom nav), not the shell's outer one.
          ? Builder(
              builder: (bodyContext) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SafeArea(bottom: false, child: _BackBar(onBack: _goBack)),
                  Expanded(
                    // The bar already took the top inset; the screen's own
                    // SafeArea shouldn't add it again.
                    child: MediaQuery.removePadding(
                      context: bodyContext,
                      removeTop: true,
                      child: widget.child,
                    ),
                  ),
                ],
              ),
            )
          : widget.child,

      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: HomiesColors.border)),
          color: HomiesColors.surface,
        ),
        child: BottomNavigationBar(
          currentIndex: _bottomIndex,
          onTap: (i) => context.go(bottomNavPaths[i]),
          backgroundColor: Colors.transparent,
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.home_outlined),                    activeIcon: Icon(Icons.home_rounded),                    label: 'Home'),
            BottomNavigationBarItem(icon: Icon(Icons.account_balance_wallet_outlined),  activeIcon: Icon(Icons.account_balance_wallet_rounded),  label: 'Finance'),
          ],
        ),
      ),
    );
  }
}

// ─── Settings screen ──────────────────────────────────────────────────────────
// A dedicated route (not a bottom sheet) so Settings behaves like every other
// section — reachable from the drawer/back stack, not just the gear icon.

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = HomiesScope.of(context);
    final user = state.currentUser!;
    final displayName = user.name.replaceAll(RegExp(r'^You \('), '').replaceAll(RegExp(r'\)$'), '');
    final unreadNotifs = state.appNotifications.where((n) => n.forUserId == user.id && !n.isRead).length;

    return SafeArea(
      child: FadeSlideIn(
        child: ListView(
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 20, 16, 0),
            child: PageHead(title: 'Settings'),
          ),

          // Profile header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Row(children: [
              Avatar(user: user),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(displayName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: HomiesColors.text)),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: HomiesColors.accentSoft,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      user.role[0].toUpperCase() + user.role.substring(1),
                      style: const TextStyle(fontSize: 11, color: HomiesColors.accentStrong, fontWeight: FontWeight.w600),
                    ),
                  ),
                ]),
              ),
            ]),
          ),

          Container(height: 1, color: HomiesColors.border),

          SettingsTile(
            icon: Icons.notifications_outlined,
            label: 'Notifications',
            badge: unreadNotifs,
            onTap: () => context.go('/app/notifications'),
          ),

          // ── Remind me about ───────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 2),
            child: Text(
              'REMIND ME ABOUT',
              style: const TextStyle(fontSize: 10, color: HomiesColors.textFaint, letterSpacing: 1.0, fontWeight: FontWeight.w700),
            ),
          ),
          _RemindToggle(
            icon: Icons.home_outlined,
            label: 'Rent due',
            value: state.notifPrefs.rent,
            onChanged: (v) {
              state.mutate(() => state.notifPrefs.rent = v);
              NotificationService.scheduleFromState(state);
            },
          ),
          _RemindToggle(
            icon: Icons.receipt_long_outlined,
            label: 'Bills due',
            value: state.notifPrefs.bills,
            onChanged: (v) {
              state.mutate(() => state.notifPrefs.bills = v);
              NotificationService.scheduleFromState(state);
            },
          ),
          _RemindToggle(
            icon: Icons.cleaning_services_outlined,
            label: 'Chores due',
            value: state.notifPrefs.chores,
            onChanged: (v) {
              state.mutate(() => state.notifPrefs.chores = v);
              NotificationService.scheduleFromState(state);
            },
          ),
          _RemindToggle(
            icon: Icons.swap_horiz_rounded,
            label: 'Chore swap requests',
            value: state.notifPrefs.parties,
            onChanged: (v) {
              state.mutate(() => state.notifPrefs.parties = v);
              NotificationService.scheduleFromState(state);
            },
          ),

          Container(height: 1, color: HomiesColors.border),

          // ── Theme ─────────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 2),
            child: Text(
              'APPEARANCE',
              style: const TextStyle(fontSize: 10, color: HomiesColors.textFaint, letterSpacing: 1.0, fontWeight: FontWeight.w700),
            ),
          ),
          _RemindToggle(
            icon: Icons.dark_mode_outlined,
            label: 'Dark mode',
            value: state.notifPrefs.darkMode,
            onChanged: (v) => state.mutate(() => state.notifPrefs.darkMode = v),
          ),

          Container(height: 1, color: HomiesColors.border),

          SettingsTile(
            icon: Icons.badge_outlined,
            label: 'Your profile',
            onTap: () => context.go('/app/profile'),
          ),
          SettingsTile(
            icon: Icons.insights_outlined,
            label: 'Tenant performance',
            onTap: () => context.go('/app/performance'),
          ),
          SettingsTile(
            icon: Icons.gavel_outlined,
            label: 'Terms & conditions',
            onTap: () => context.go('/app/terms'),
          ),
          SettingsTile(
            icon: Icons.privacy_tip_outlined,
            label: 'Privacy policy & terms',
            onTap: () => context.push('/legal'),
          ),
          SettingsTile(
            icon: Icons.mail_outline,
            label: 'Contact us',
            onTap: () => contactLeasely(context),
          ),
          SettingsTile(
            icon: Icons.block,
            label: 'Blocked people',
            onTap: () => context.go('/app/blocked'),
          ),

          Container(height: 1, color: HomiesColors.border),

          SettingsTile(
            icon: Icons.logout_rounded,
            label: 'Sign out',
            color: HomiesColors.danger,
            onTap: () async {
              await state.signOut();
              if (context.mounted) context.go('/login');
            },
          ),
          SettingsTile(
            icon: Icons.delete_forever_outlined,
            label: 'Delete account',
            color: HomiesColors.danger,
            onTap: () async {
              final deleted = await showDialog<bool>(
                context: context,
                barrierDismissible: false,
                builder: (_) => const _DeleteAccountDialog(),
              );
              if (deleted == true && context.mounted) context.go('/login');
            },
          ),

          const SizedBox(height: 16),
        ],
        ),
      ),
    );
  }
}

// ─── Delete account (confirmation + reauth) ──────────────────────────────────
//
// Apple Guideline 5.1.1(v): apps that let users create an account must let them
// initiate account deletion from within the app. Firebase requires a recent
// login before deletion, so real accounts must re-enter their password here;
// demo / local-only sessions skip the password entirely.

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _passCtrl = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirm(HomiesState state, {required bool needsPassword}) async {
    if (needsPassword && _passCtrl.text.isEmpty) {
      setState(() => _error = 'Enter your password to confirm.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await state.deleteAccount(_passCtrl.text);
    if (!mounted) return;
    if (result.ok) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _busy = false;
        _error = result.error ?? 'Could not delete your account.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = HomiesScope.of(context);
    final needsPassword = state.hasFirebaseAccount;

    return AlertDialog(
      scrollable: true,
      title: const Text('Delete account'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'This permanently deletes your account. This cannot be undone.',
            style: TextStyle(fontSize: 14, height: 1.5),
          ),
          const SizedBox(height: 10),
          const Text('This removes:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          ...const [
            'Your sign-in and profile details',
            'Your membership of your current house',
            'Your room posts, applications, inspection requests and reviews',
            'Messages you sent and files you uploaded',
            'Your saved reminders and preferences on this device',
          ].map((t) => Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text('•  $t', style: const TextStyle(fontSize: 13, height: 1.4, color: HomiesColors.textDim)),
              )),
          const SizedBox(height: 6),
          const Text(
            'Shared bills and payment records stay with your house.',
            style: TextStyle(fontSize: 13, height: 1.4, color: HomiesColors.textDim),
          ),
          if (needsPassword) ...[
            const SizedBox(height: 14),
            const Text(
              'Re-enter your password to confirm.',
              style: TextStyle(fontSize: 13, color: HomiesColors.textDim),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _passCtrl,
              obscureText: true,
              enabled: !_busy,
              decoration: const InputDecoration(hintText: 'Password'),
              onSubmitted: (_) => _busy ? null : _confirm(state, needsPassword: needsPassword),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(fontSize: 13, color: HomiesColors.danger)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _busy ? null : () => _confirm(state, needsPassword: needsPassword),
          style: TextButton.styleFrom(foregroundColor: HomiesColors.danger),
          child: _busy
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Delete account'),
        ),
      ],
    );
  }
}

class SettingsTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final int badge;
  final Color? color;
  final VoidCallback onTap;

  const SettingsTile({
    super.key,
    required this.icon,
    required this.label,
    this.badge = 0,
    this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = color ?? HomiesColors.text;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
        child: Row(children: [
          Icon(icon, size: 20, color: color ?? HomiesColors.textDim),
          const SizedBox(width: 14),
          Expanded(
            child: Text(label, style: TextStyle(fontSize: 14, color: fg, fontWeight: FontWeight.w500)),
          ),
          if (badge > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(color: HomiesColors.accent, borderRadius: BorderRadius.circular(20)),
              child: Text('$badge', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
            ),
          if (color == null)
            const Icon(Icons.chevron_right, size: 18, color: HomiesColors.textFaint),
        ]),
      ),
    );
  }
}

// ─── Remind toggle (inline switch row in settings sheet) ─────────────────────

class _RemindToggle extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _RemindToggle({required this.icon, required this.label, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      child: Row(children: [
        Icon(icon, size: 18, color: HomiesColors.textDim),
        const SizedBox(width: 14),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 14, color: HomiesColors.text))),
        Switch(
          value: value,
          onChanged: onChanged,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ]),
    );
  }
}

// ─── Marketplace-only shell (non-member) ─────────────────────────────────────
// Signed-in users who aren't in a house yet only see the room marketplace.

void showProfileSheet(BuildContext context, User user) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    // Match the linen page background (HomiesColors.bg) instead of the
    // default sheet white — this sheet reads as a profile page, not a card.
    backgroundColor: HomiesColors.bg,
    builder: (_) => MarketplaceProfileSheet(user: user),
  );
}

/// Avatar in the marketplace-only app bar that opens [showProfileSheet].
class ProfileAvatarButton extends StatelessWidget {
  final User user;
  const ProfileAvatarButton({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => showProfileSheet(context, user),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Avatar.sm(user),
      ),
    );
  }
}

class _MarketplaceOnlyShell extends StatelessWidget {
  final User user;
  final Widget child;
  const _MarketplaceOnlyShell({required this.user, required this.child});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: HomiesColors.border),
        ),
        actions: [
          Padding(padding: const EdgeInsets.only(right: 12), child: ProfileAvatarButton(user: user)),
        ],
      ),
      body: child,
    );
  }
}

// ─── Marketplace-only shell: account/profile sheet ───────────────────────────
// Reached via the avatar in the top-right corner (replaces the old bare
// "Settings" gear) — a profile header up top, with settings actions grouped
// underneath, mirroring the pattern the full member shell uses in _SettingsSheet.

class MarketplaceProfileSheet extends StatelessWidget {
  final User user;
  const MarketplaceProfileSheet({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    final state = HomiesScope.of(context);
    const subtitle = 'Browsing';

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(top: 12, bottom: 4),
              decoration: BoxDecoration(color: HomiesColors.border, borderRadius: BorderRadius.circular(2)),
            ),
          ),

          // Profile header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Row(children: [
              Avatar(user: user),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(user.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: HomiesColors.text)),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: HomiesColors.accentSoft,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      subtitle,
                      style: const TextStyle(fontSize: 11, color: HomiesColors.accentStrong, fontWeight: FontWeight.w600),
                    ),
                  ),
                ]),
              ),
            ]),
          ),

          Container(height: 1, color: HomiesColors.border),

          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 2),
            child: Text(
              'SETTINGS',
              style: const TextStyle(fontSize: 10, color: HomiesColors.textFaint, letterSpacing: 1.0, fontWeight: FontWeight.w700),
            ),
          ),
          SettingsTile(
            icon: Icons.logout_rounded,
            label: 'Sign out',
            color: HomiesColors.danger,
            onTap: () async {
              Navigator.pop(context);
              await state.signOut();
              if (context.mounted) context.go('/login');
            },
          ),

          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

// ─── Drawer item ──────────────────────────────────────────────────────────────

class _DrawerItem extends StatelessWidget {
  final NavSection section;
  final bool active;
  final int? badge;
  const _DrawerItem({required this.section, required this.active, this.badge});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: () {
            final nav = Navigator.of(context);
            if (nav.canPop()) nav.pop();
            context.go(section.path);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeInOut,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: active ? HomiesColors.accentSoft : Colors.transparent,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Row(children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 160),
                child: Icon(
                  section.icon,
                  key: ValueKey(active),
                  color: active ? HomiesColors.accent : HomiesColors.textFaint,
                  size: 19,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  section.label,
                  style: TextStyle(
                    color: active ? HomiesColors.accentStrong : HomiesColors.text,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                    fontSize: 14,
                  ),
                ),
              ),
              if (badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: HomiesColors.accent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '$badge',
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}


/// "‹ Back" row shown above inner screens (everything except Home/Finance).
class _BackBar extends StatelessWidget {
  final VoidCallback onBack;
  const _BackBar({required this.onBack});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 0, 0),
        child: TextButton.icon(
          onPressed: onBack,
          style: TextButton.styleFrom(
            foregroundColor: HomiesColors.accent,
            padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
            textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          icon: const Icon(Icons.chevron_left_rounded, size: 28),
          label: const Text('Back'),
        ),
      ),
    );
  }
}
