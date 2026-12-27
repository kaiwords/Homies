import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:homies_mobile/router.dart';
import 'package:homies_mobile/screens/housemates.dart';
import 'package:homies_mobile/state/app_state.dart';
import 'package:homies_mobile/state/models.dart';
import 'package:homies_mobile/theme.dart';
import 'package:homies_mobile/util/invite_code.dart';

class _FakeState extends HomiesState {
  InviteLookup lookup = const InviteLookup(role: 'tenant', emailHint: 's***@example.test');
  AuthResult join = const AuthResult.success();
  String? lookedUp;

  @override
  Future<InviteLookup> lookUpInvite(String code) async {
    lookedUp = code;
    return lookup;
  }

  @override
  Future<AuthResult> joinHouseByCode(String code) async => join;
}

void main() {
  test('new codes survive being typed back in any style', () {
    for (var i = 0; i < 200; i++) {
      final code = newInviteCode();
      expect(code, matches(RegExp(r'^[A-HJKMNP-Z2-9]{4}-[A-HJKMNP-Z2-9]{4}$')));
      expect(normalizeInviteCode(' ${code.toLowerCase().replaceAll('-', ' ')} '), code);
    }
    expect(normalizeInviteCode('hmi3f9a'), 'HMI-3F9A');
    expect(normalizeInviteCode('hello'), isNull);
  });

  test('only invite links are turned into invite pages', () {
    expect(inviteRouteFor(Uri.parse(inviteLink('K7QM-2XRD'))), '/invite/K7QM-2XRD');
    expect(inviteRouteFor(Uri.parse('homies://invite/HMI-3F9A')), '/invite/HMI-3F9A');
    expect(inviteRouteFor(Uri.parse('leasely://invite/junk')), '/invite');
    expect(inviteRouteFor(Uri.parse('leasely://admin/x')), isNull);
    expect(inviteRouteFor(Uri.parse('/invite/K7QM-2XRD')), isNull);
  });

  test('the invite message has the code and the link', () {
    final text = inviteShareText(Invite(code: 'K7QM-2XRD', role: 'tenant', sentAt: ''));
    expect(text, contains('enter K7QM-2XRD.'));
    expect(text, contains('leasely://invite/K7QM-2XRD'));
  });

  Future<dynamic> open(WidgetTester tester, _FakeState state) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // The test font is about twice as wide as a real one.
    tester.platformDispatcher.textScaleFactorTestValue = 0.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final router = buildRouter(state, refreshListenable: state);
    await tester.pumpWidget(HomiesScope(
      state: state,
      child: MaterialApp.router(theme: buildHomiesTheme(), routerConfig: router),
    ));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets('a signed-out person types a code and is taken to sign up', (tester) async {
    final state = _FakeState();
    await open(tester, state);
    await tester.ensureVisible(find.text('Have an invite code?'));
    await tester.tap(find.text('Have an invite code?'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'nope');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.textContaining("doesn't look like"), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'k7qm 2xrd');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(state.lookedUp, 'K7QM-2XRD');
    await tester.tap(find.text('Create account & join'));
    await tester.pumpAndSettle();
    expect(find.text('Code K7QM-2XRD · as a tenant'), findsOneWidget);
    expect(find.textContaining('s***@example.test'), findsOneWidget);
  });

  testWidgets('an invite link opens the invite, and a failed join says why', (tester) async {
    final state = _FakeState()..join = const AuthResult.failure('Sent to someone else.');
    state.users = [
      User(id: 'u1', name: 'Sam', initials: 'S', role: 'tenant', email: 's@example.test', phone: '', member: false),
    ];
    state.session.userId = 'u1';
    final router = await open(tester, state);
    router.go(inviteLink('K7QM-2XRD'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Join house'));
    await tester.pumpAndSettle();
    expect(find.text('Sent to someone else.'), findsOneWidget);
    expect(find.text('Join house'), findsOneWidget);
  });

  testWidgets('a used code shows the reason', (tester) async {
    final state = _FakeState()..lookup = const InviteLookup.failure('This invite has already been used.');
    final router = await open(tester, state);
    router.go('/invite/K7QM-2XRD');
    await tester.pumpAndSettle();
    expect(find.text('This invite has already been used.'), findsOneWidget);
    expect(find.text('Create account & join'), findsNothing);
  });
}
