import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:homies_mobile/screens/listings.dart';
import 'package:homies_mobile/screens/messages.dart';
import 'package:homies_mobile/state/app_state.dart';
import 'package:homies_mobile/state/models.dart';
import 'package:homies_mobile/state/public_profile.dart';
import 'package:homies_mobile/state/safety.dart';
import 'package:homies_mobile/theme.dart';
import 'package:homies_mobile/util/content_filter.dart';
import 'package:homies_mobile/util/format.dart';

class _Store implements SafetyStore {
  final reports = <SafetyReport>[];
  Map<String, String>? saved;
  bool fail = false;

  @override
  Future<void> sendReport(SafetyReport r) async {
    if (fail) throw StateError('offline');
    reports.add(r);
  }

  @override
  Future<void> saveBlocked(String uid, Map<String, String> blocked) async {
    if (fail) throw StateError('offline');
    saved = blocked;
  }
}

class _NoProfiles implements ProfileStore {
  @override
  Future<Map<String, dynamic>?> read(String uid) async => null;
  @override
  Future<void> write(String uid, Map<String, dynamic> data) async {}
  @override
  Future<void> remove(String uid) async {}
}

User _user(String id, String name) =>
    User(id: id, name: name, initials: name[0], role: 'tenant', email: '$id@example.test', phone: '1');

HomiesState _state(_Store store) {
  SharedPreferences.setMockInitialValues({});
  final s = HomiesState(profileStore: _NoProfiles(), safetyStore: store);
  s.session = Session(userId: 'me');
  s.users = [_user('me', 'Mia'), _user('sam', 'Sam')];
  s.listings = [
    Listing(id: 'l1', type: 'tenant-wanted', by: 'out', title: 'Sunny room', suburb: 'Newtown', createdAt: todayIso()),
    Listing(id: 'l2', type: 'tenant-wanted', by: 'me', title: 'My own room', suburb: 'Enmore', createdAt: todayIso()),
  ];
  s.messages = Messages(group: [
    Message(id: 'm1', from: 'sam', text: 'From Sam', at: DateTime.now().toIso8601String()),
    Message(id: 'm2', from: 'me', text: 'From me', at: DateTime.now().toIso8601String()),
  ], dms: {});
  return s;
}

Future<void> _show(WidgetTester t, HomiesState s, Widget screen) async {
  t.view.physicalSize = const Size(1200, 3000);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(HomiesScope(
    state: s,
    child: MaterialApp(theme: buildHomiesTheme(), home: Scaffold(body: screen)),
  ));
  await t.pump(const Duration(seconds: 1));
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.tap(f);
  await t.pump(const Duration(milliseconds: 500));
  await t.pump(const Duration(milliseconds: 500));
}

void main() {
  setUpAll(() => initializeDateFormatting('en_AU'));

  test('the word filter refuses abuse and lets ordinary text through', () {
    for (final bad in ['You RETARD', 'kill yourself', 'k1ll  yourself', "I'll kill you", 'sex for rent', r'wh0re$']) {
      expect(isObjectionable(bad), isTrue, reason: bad);
    }
    for (final ok in [
      'Sunny double room in Cockburn', 'From Scunthorpe', 'We have a Maine coon', 'See you Friday xxx',
      'No fags inside please', 'This bloody heater is shit', 'Fire retardant paint', 'Room 4, 5/12 Smith St, \$310',
      'The rent is due. Class assessment therapist cocktail', '',
    ]) {
      expect(isObjectionable(ok), isFalse, reason: ok);
    }
  });

  testWidgets('a post can be reported to Leasely', (t) async {
    final store = _Store();
    await _show(t, _state(store), const ListingsScreen());
    await _tap(t, find.byIcon(Icons.more_vert).first);
    await _tap(t, find.text('Report post'));
    await _tap(t, find.text('Select a reason'));
    await _tap(t, find.text('Fake listing or scam').last);
    await _tap(t, find.text('Send report'));
    final r = store.reports.single;
    expect((r.reporter, r.against, r.kind, r.targetId, r.reason), ('me', 'out', 'post', 'l1', 'scam'));
    expect(r.content, contains('Sunny room'));
    expect(find.textContaining('Report sent'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('a report that fails says so and keeps the form', (t) async {
    final store = _Store()..fail = true;
    await _show(t, _state(store), const ListingsScreen());
    await _tap(t, find.byIcon(Icons.more_vert).first);
    await _tap(t, find.text('Report post'));
    await _tap(t, find.text('Select a reason'));
    await _tap(t, find.text('Something else').last);
    await _tap(t, find.text('Send report'));
    expect(find.textContaining("wasn't sent"), findsOneWidget);
    expect(find.text('Send report'), findsOneWidget);
  });

  testWidgets('blocking from a post hides it, tells Leasely and can be undone', (t) async {
    final store = _Store();
    final s = _state(store);
    await _show(t, s, const ListingsScreen());
    expect(find.text('Sunny room'), findsOneWidget);
    await _tap(t, find.byIcon(Icons.more_vert).first);
    await _tap(t, find.text('Block this person'));
    await _tap(t, find.text('Block'));
    expect(find.text('Sunny room'), findsNothing);
    expect(find.text('My own room'), findsOneWidget);
    expect(store.saved!.keys, ['out']);
    expect(store.reports.single.reason, 'blocked');
    await s.unblockUser('out');
    await t.pump();
    expect(find.text('Sunny room'), findsOneWidget);
    expect(store.saved, isEmpty);
    await t.pump(const Duration(seconds: 5));
  });

  test('a block that could not be saved is undone', () async {
    final s = _state(_Store()..fail = true);
    final r = await s.blockUser('sam', 'Sam');
    expect(r.ok, isFalse);
    expect(s.blocked, isEmpty);
  });

  test("the block list stays out of the house's shared user records", () async {
    final s = _state(_Store());
    await s.blockUser('sam', 'Sam');
    expect(s.users.first.toJson().toString(), isNot(contains('blocked')));
  });

  testWidgets('house chat: blocked people disappear, abusive text is not sent', (t) async {
    final s = _state(_Store());
    await _show(t, s, const MessagesScreen());
    expect(find.text('From Sam'), findsOneWidget);
    await t.longPress(find.text('From Sam'));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Report message'), findsOneWidget);
    await _tap(t, find.text('Block Sam'));
    await _tap(t, find.text('Block'));
    expect(find.text('From Sam'), findsNothing);
    expect(find.text('From me'), findsOneWidget);
    expect(s.messages.group, hasLength(2), reason: 'hidden here only, not deleted for the house');

    await t.pump(const Duration(seconds: 5)); // the message covers the Send button
    await t.pump(const Duration(seconds: 1));
    await t.enterText(find.byType(TextField).last, 'kill yourself');
    await t.pump();
    await _tap(t, find.byIcon(Icons.send_rounded));
    expect(find.text("This can't be posted"), findsOneWidget);
    expect(s.messages.group, hasLength(2));
    await _tap(t, find.text('OK'));
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('people can delete their own post', (t) async {
    final s = _state(_Store());
    await _show(t, s, const ListingsScreen());
    await _tap(t, find.byIcon(Icons.more_vert).last);
    await _tap(t, find.text('Delete post'));
    await _tap(t, find.text('Delete'));
    expect(s.listings.map((l) => l.id), ['l1']);
  });
}
