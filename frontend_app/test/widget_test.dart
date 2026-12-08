import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:homies_mobile/state/app_state.dart';
import 'package:homies_mobile/state/models.dart';
import 'package:homies_mobile/theme.dart';
import 'package:homies_mobile/widgets/avatar.dart';

void main() {
  testWidgets('Avatar renders user initials', (tester) async {
    final user = User(
      id: 'u-test',
      name: 'Test User',
      initials: 'TU',
      role: 'tenant',
      email: 'test@example.com',
      phone: '',
    );
    await tester.pumpWidget(MaterialApp(
      theme: buildHomiesTheme(),
      home: Scaffold(body: Avatar(user: user)),
    ));
    expect(find.text(user.initials), findsOneWidget);
  });

  test('a fresh state holds no demo data, so real accounts start clean', () {
    final s = HomiesState();
    expect(s.session.userId, isNull);
    expect(s.users, isEmpty);
    expect(s.bills, isEmpty);
    expect(s.listings, isEmpty);
    expect(s.postMessages, isEmpty);
    expect(s.maintenanceContacts, isEmpty);
    expect(s.property.setupComplete, isFalse);
  });
}
