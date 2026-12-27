import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:homies_mobile/screens/housemates.dart';
import 'package:homies_mobile/screens/listings.dart';
import 'package:homies_mobile/screens/profile.dart';
import 'package:homies_mobile/state/app_state.dart';
import 'package:homies_mobile/state/models.dart';
import 'package:homies_mobile/state/public_profile.dart';
import 'package:homies_mobile/theme.dart';
import 'package:homies_mobile/widgets/profile_sheet.dart';

class FakeStore implements ProfileStore {
  final docs = <String, Map<String, dynamic>>{};
  bool down = false;
  int reads = 0;

  @override
  Future<Map<String, dynamic>?> read(String uid) async {
    reads++;
    if (down) throw StateError('down');
    return docs[uid];
  }

  @override
  Future<void> write(String uid, Map<String, dynamic> data) async {
    if (down) throw StateError('down');
    docs[uid] = data;
  }

  @override
  Future<void> remove(String uid) async {
    if (down) throw StateError('down');
    docs.remove(uid);
  }
}

User _user(String id, String name, String role) => User(
      id: id,
      name: name,
      initials: name.substring(0, 2).toUpperCase(),
      role: role,
      email: '$id@example.com',
      phone: '0400 000 000',
      lifestyle: Lifestyle(pets: 'none', drugs: 'occasionally', about: 'Hello from $id'),
      emergency: EmergencyContact(name: 'Mum', phone: '0411'),
    );

HomiesState _state(FakeStore store, String signedInAs) {
  final s = HomiesState(profileStore: store);
  s.users = [_user('lh', 'Alex Lee', 'leaseholder'), _user('t1', 'Sam Ray', 'tenant'), _user('t2', 'Kim Fox', 'tenant')];
  s.session.userId = signedInAs;
  return s;
}

Future<void> _pump(WidgetTester tester, HomiesState state, Widget child) async {
  // Wide, because the test font is much wider than the real one.
  tester.view.physicalSize = const Size(800, 3600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: buildHomiesTheme(),
    home: HomiesScope(state: state, child: Scaffold(body: child)),
  ));
  await tester.pumpAndSettle();
}

final _switch = find.widgetWithText(SwitchListTile, 'Show my profile on room and housemate ads');

void main() {
  setUpAll(() => initializeDateFormatting('en_AU'));
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the public copy holds no contact, document or drug-use details', () {
    final j = PublicProfile.fromUser(_user('t1', 'Sam Ray', 'tenant')).toJson();
    expect(j.keys, unorderedEquals(['name', 'initials', 'role', 'lifestyle']));
    expect((j['lifestyle'] as Map).containsKey('drugs'), isFalse);
  });

  test('a stranger is looked up once, and stays unnamed while hidden', () async {
    final store = FakeStore();
    final s = _state(store, 't1');
    expect(s.personFor('x'), isNull);
    await Future<void>.delayed(Duration.zero);
    expect(s.personFor('x'), isNull);
    expect(store.reads, 1);
  });

  testWidgets('hidden by default; switching on publishes, switching off removes', (tester) async {
    final store = FakeStore();
    await _pump(tester, _state(store, 't1'), const ProfileScreen());
    expect(tester.widget<SwitchListTile>(_switch).value, isFalse);

    await tester.tap(_switch);
    await tester.pump();
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();
    expect(store.docs['t1']?['name'], 'Sam Ray');

    await tester.tap(_switch);
    await tester.pump();
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();
    expect(store.docs, isEmpty);
  });

  testWidgets('a refused change is reported, not shown as done', (tester) async {
    final store = FakeStore();
    await _pump(tester, _state(store, 't1'), const ProfileScreen());
    await tester.tap(_switch);
    await tester.pump();
    store.down = true;
    await tester.tap(find.text('Save profile'));
    await tester.pumpAndSettle();
    expect(find.textContaining("couldn't be updated"), findsOneWidget);
    expect(find.text("This setting couldn't be checked."), findsOneWidget);
    expect(store.docs, isEmpty);
  });

  testWidgets('a hidden stranger shows as private, a visible one shows details', (tester) async {
    final store = FakeStore();
    final s = _state(store, 't1');
    await _pump(tester, s, PersonProfileSheet(state: s, userId: 'x'));
    expect(find.text('This person keeps their profile private.'), findsOneWidget);

    store.docs['y'] = PublicProfile.fromUser(_user('y', 'Jo Park', 'tenant')).toJson();
    await _pump(tester, s, PersonProfileSheet(key: UniqueKey(), state: s, userId: 'y'));
    expect(find.text('Jo Park'), findsOneWidget);
    expect(find.textContaining('Hello from y'), findsOneWidget);
    expect(find.textContaining('@example.com'), findsNothing);
  });

  testWidgets('the leaseholder sees a hidden tenant; another tenant does not', (tester) async {
    final store = FakeStore();
    for (final (viewer, sees) in [('lh', true), ('t2', false)]) {
      final s = _state(store, viewer);
      s.findUser('t1')!.shareLifestyle = false;
      await _pump(tester, s, PersonProfileSheet(key: UniqueKey(), state: s, userId: 't1'));
      expect(find.textContaining('Hello from t1'), sees ? findsOneWidget : findsNothing);
      expect(find.text('This person keeps their profile private.'), sees ? findsNothing : findsOneWidget);
    }
  });

  testWidgets("a tenant sees a housemate's emergency contact, but strangers never do", (tester) async {
    final store = FakeStore();
    final s = _state(store, 't2');
    await _pump(tester, s, const HousematesScreen());
    final card = find.ancestor(of: find.text('Sam Ray'), matching: find.byType(Row)).first;
    await tester.tap(find.descendant(of: card, matching: find.byIcon(Icons.more_vert)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View details'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Mum'), findsOneWidget);

    await tester.pumpWidget(const SizedBox()); // drop the open sheet
    store.docs['y'] = PublicProfile.fromUser(_user('y', 'Jo Park', 'tenant')).toJson();
    await _pump(tester, s, PersonProfileSheet(key: UniqueKey(), state: s, userId: 'y'));
    expect(find.text('Jo Park'), findsOneWidget);
    expect(find.textContaining('Mum'), findsNothing);
  });

  testWidgets('tapping the poster of an ad opens their profile, or says it is private', (tester) async {
    final store = FakeStore();
    store.docs['y'] = PublicProfile.fromUser(_user('y', 'Jo Park', 'tenant')).toJson();
    final s = _state(store, 't1');
    s.listings = [
      Listing(id: 'l1', type: 'room-wanted', by: 'y', title: 'Room please', createdAt: '2026-12-21'),
      Listing(id: 'l2', type: 'room-wanted', by: 'z', title: 'Need a room', createdAt: '2026-12-21'),
    ];
    await _pump(tester, s, const ListingsScreen());
    await tester.tap(find.text('People looking'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jo Park'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hello from y'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leasely user'));
    await tester.pumpAndSettle();
    expect(find.text('This person keeps their profile private.'), findsOneWidget);
  });
}
