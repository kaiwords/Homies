import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:homies_mobile/screens/messages.dart';
import 'package:homies_mobile/state/app_state.dart';
import 'package:homies_mobile/state/models.dart';
import 'package:homies_mobile/theme.dart';

User _user(String id, String name) => User(
      id: id,
      name: name,
      initials: name.substring(0, 2).toUpperCase(),
      role: 'tenant',
      email: '$id@example.com',
      phone: '',
    );

Message _poll(String id, String from, {bool pinned = false}) => Message(
      id: id,
      from: from,
      text: '',
      at: '2026-12-21T09:00:00.000',
      type: 'poll',
      pinned: pinned,
      poll: MessagePoll(
        question: 'Which night suits everyone for the house dinner?',
        options: [
          PollOption(id: 'a', text: 'Friday', addedBy: from),
          PollOption(id: 'b', text: 'Saturday', addedBy: from),
        ],
        votes: {
          'a': ['u1', 'u2'],
          'b': ['u2'],
        },
      ),
    );

void main() {
  setUpAll(() => initializeDateFormatting('en_AU'));

  // The chat column is narrower than the screen on iPad, so bubbles must be
  // sized by their row and not by the screen.
  for (final entry in {
    'iPhone': const Size(390, 844),
    'iPad 13"': const Size(1032, 1376),
    'iPad 13" landscape': const Size(1376, 1032),
  }.entries) {
    testWidgets('polls and long messages fit on ${entry.key}', (tester) async {
      tester.view.physicalSize = entry.value;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final state = HomiesState();
      state.users = [_user('u1', 'Alex Lee'), _user('u2', 'Sam Ray')];
      state.session.userId = 'u1';
      state.messages = Messages(group: [
        _poll('p1', 'u1'),
        _poll('p2', 'u2', pinned: true),
        Message(
          id: 't1',
          from: 'u2',
          text: 'A long message that needs to wrap. ' * 12,
          at: '2026-12-21T09:05:00.000',
          pinned: true,
        ),
      ], dms: {});

      await tester.pumpWidget(MaterialApp(
        theme: buildHomiesTheme(),
        home: HomiesScope(
          state: state,
          child: const Scaffold(body: MessagesScreen()),
        ),
      ));
      // Overflow is only reported on paint, and the screen fades in from fully
      // transparent, so wait for the fade to finish.
      await tester.pumpAndSettle();

      expect(find.text('Friday', skipOffstage: false), findsWidgets);
      expect(tester.takeException(), isNull);

      // Two of the three votes went to option a, so its bar is 2/3 full.
      final fill = find.byKey(const ValueKey('poll-fill-a')).first;
      final bar = find.descendant(of: fill, matching: find.byType(ColoredBox));
      expect(
        tester.getSize(bar).width / tester.getSize(fill).width,
        closeTo(2 / 3, 0.01),
      );
    });
  }
}
