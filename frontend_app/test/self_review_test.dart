import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:homies_mobile/screens/housemates.dart';
import 'package:homies_mobile/state/app_state.dart';
import 'package:homies_mobile/state/models.dart';
import 'package:homies_mobile/theme.dart';

User _user(String id, String name, String role) => User(
      id: id,
      name: name,
      initials: name.substring(0, 2).toUpperCase(),
      role: role,
      email: '$id@example.com',
      phone: '',
    );

LeaseholderReview _review(String id, String from, {int rating = 5}) => LeaseholderReview(
      id: id,
      leaseholderId: 'lh',
      fromUserId: from,
      fromUserName: from,
      rating: rating,
      body: 'Review text from $from',
      date: '2026-12-21',
    );

HomiesState _state(String signedInAs) {
  final s = HomiesState();
  s.users = [_user('lh', 'Alex Lee', 'leaseholder'), _user('t1', 'Sam Ray', 'tenant')];
  s.session.userId = signedInAs;
  return s;
}

Future<void> _pump(WidgetTester tester, HomiesState state) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: buildHomiesTheme(),
    home: HomiesScope(state: state, child: const Scaffold(body: HousematesScreen())),
  ));
  await tester.pump();
}

void main() {
  setUpAll(() => initializeDateFormatting('en_AU'));
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a self-review is refused and nothing is saved', () {
    final s = _state('lh');
    expect(s.addLhReview(_review('r1', 'lh')), isFalse);
    expect(s.lhReviews, isEmpty);
  });

  test('a housemate can review, and a second review replaces the first', () {
    final s = _state('t1');
    expect(s.addLhReview(_review('r1', 't1', rating: 2)), isTrue);
    expect(s.addLhReview(_review('r2', 't1', rating: 4)), isTrue);
    expect(s.reviewsFor('lh').map((r) => r.rating), [4]);
  });

  test('a self-review saved earlier is not counted', () {
    final s = _state('t1');
    s.lhReviews = [_review('old', 'lh'), _review('r1', 't1', rating: 3)];
    expect(s.reviewsFor('lh').map((r) => r.id), ['r1']);
  });

  testWidgets('a leaseholder sees no review button for themselves', (tester) async {
    final s = _state('lh')..lhReviews = [_review('old', 'lh')];
    await _pump(tester, s);
    expect(find.text('Leaseholder reviews'), findsOneWidget);
    expect(find.text('What your housemates say about you.'), findsOneWidget);
    expect(find.text('Review'), findsNothing);
    expect(find.text('Edit review'), findsNothing);
    expect(find.text('Review text from lh'), findsNothing);
  });

  testWidgets('a tenant can still review their leaseholder', (tester) async {
    await _pump(tester, _state('t1'));
    expect(find.text('Review'), findsOneWidget);
  });
}
