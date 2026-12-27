import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:homies_mobile/screens/house_rules.dart';
import 'package:homies_mobile/screens/leaving.dart';
import 'package:homies_mobile/screens/property.dart';
import 'package:homies_mobile/state/app_state.dart';
import 'package:homies_mobile/state/models.dart';
import 'package:homies_mobile/theme.dart';
import 'package:homies_mobile/util/media.dart';

HomiesState _house() {
  SharedPreferences.setMockInitialValues({});
  final s = HomiesState();
  s.session = Session(userId: 'u1');
  s.users = [User(id: 'u1', name: 'Lee Holder', initials: 'LH', role: 'leaseholder', email: 'l@example.test', phone: '1')];
  s.property = Property(id: 'p1', address: '1 Test St', setupComplete: true, leaseStart: '2020-02-01');
  s.houseRules = [HouseRule(id: 'r1', text: 'No shoes inside', addedBy: 'u1', addedAt: '2026-01-01')];
  return s;
}

/// Shows [screen] the way the app does, inside a shell with its own navigator.
/// The pop-up bug only shows there: pop-ups open on the outer navigator.
Future<void> _open(WidgetTester t, HomiesState s, Widget screen) async {
  t.view.physicalSize = const Size(390, 2400);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final router = GoRouter(routes: [
    ShellRoute(
      builder: (_, _, child) => Scaffold(body: child),
      routes: [GoRoute(path: '/', builder: (_, _) => screen)],
    ),
  ]);
  addTearDown(router.dispose);
  await t.pumpWidget(HomiesScope(
    state: s,
    child: MaterialApp.router(theme: buildHomiesTheme(), routerConfig: router),
  ));
  await t.pump(const Duration(seconds: 1));
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pump(const Duration(milliseconds: 500));
  await t.pump(const Duration(milliseconds: 500));
}

/// Runs [body] without failing on layout warnings: the test font is much wider
/// than the real one, and layout isn't what is checked here.
void _testButtons(String name, Future<void> Function(WidgetTester) body) => testWidgets(name, (t) async {
      final report = FlutterError.onError;
      FlutterError.onError = (d) {
        final text = d.exceptionAsString();
        if (!text.contains('overflowed') && !text.contains('ink splashes may be invisible')) report?.call(d);
      };
      try {
        await body(t);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 10));
      } finally {
        FlutterError.onError = report;
      }
    });

void main() {
  setUpAll(() => initializeDateFormatting('en_AU'));

  _testButtons('answering a pop-up closes only the pop-up', (t) async {
    final s = _house();
    await _open(t, s, const HouseRulesScreen());
    await _tap(t, find.text('Remove').first);
    expect(find.byType(AlertDialog), findsOneWidget);
    await _tap(t, find.text('Cancel'));
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('No shoes inside'), findsOneWidget);

    await _tap(t, find.text('Remove').first);
    await _tap(t, find.descendant(of: find.byType(AlertDialog), matching: find.text('Remove')));
    expect(find.byType(AlertDialog), findsNothing);
    expect(s.houseRules, isEmpty);
  });

  _testButtons('Edit on Property saves', (t) async {
    final s = _house();
    await _open(t, s, const PropertyScreen());
    await _tap(t, find.text('Edit').first);
    expect(find.text('Edit property'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, '1 Test St'), '2 New St');
    await t.pump();
    await _tap(t, find.text('Save'));
    expect(s.property.address, '2 New St');
    expect(s.property.leaseStart, '2020-02-01');
  });

  _testButtons('Give notice works with the date it starts on', (t) async {
    final s = _house();
    await _open(t, s, const LeavingScreen());
    await _tap(t, find.widgetWithText(ElevatedButton, 'Give notice'));
    expect(s.notices, hasLength(1));
  });

  test('Word files upload as Word, unknown files are refused', () {
    expect(uploadMimeFor('DOCX'), contains('wordprocessingml'));
    expect(uploadMimeFor('exe'), isNull);
  });
}
