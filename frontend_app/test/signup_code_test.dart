import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:homies_mobile/screens/signup.dart';
import 'package:homies_mobile/state/app_state.dart';
import 'package:homies_mobile/theme.dart';

void main() {
  testWidgets('with codes off, details create the account directly', (tester) async {
    tester.view.physicalSize = const Size(1200, 2600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildHomiesTheme(),
      home: HomiesScope(state: HomiesState(), child: const SignupScreen(emailCode: false)),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leaseholder'));
    await tester.pumpAndSettle();
    expect(find.text('Create account →'), findsOneWidget);
    expect(find.text('Continue →'), findsNothing);
    // Nothing is created until the terms are agreed to.
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(1), 'sam@example.test');
    await tester.enterText(fields.at(3), 'secret12');
    await tester.tap(find.text('Create account →'));
    await tester.pump();
    expect(find.textContaining('Tick the box'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  // Runs the sign-up form with a fake server and records what it was sent.
  Future<List<http.Request>> openForm(
    WidgetTester tester,
    http.Response Function(http.Request) answer,
  ) async {
    tester.view.physicalSize = const Size(1200, 2600);
    addTearDown(tester.view.reset);
    final sent = <http.Request>[];
    await tester.pumpWidget(MaterialApp(
      theme: buildHomiesTheme(),
      home: HomiesScope(state: HomiesState(), child: const SignupScreen(emailCode: true)),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leaseholder'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Sam Lee');
    await tester.enterText(fields.at(1), 'sam@example.test');
    await tester.enterText(fields.at(3), 'secret12');
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await http.runWithClient(() async {
      await tester.tap(find.text('Continue →'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }, () => MockClient((r) async {
          sent.add(r);
          return answer(r);
        }));
    return sent;
  }

  testWidgets('details lead to the code step, never straight to an account', (tester) async {
    final sent = await openForm(tester, (_) => http.Response('{"ok":true}', 200));
    expect(sent.single.url.path, endsWith('/signupApi/code'));
    expect(jsonDecode(sent.single.body), {'email': 'sam@example.test'});
    expect(find.text('Check your email'), findsOneWidget);
    expect(find.textContaining('sam@example.test'), findsOneWidget);
    // Resend is held back for a minute, then offered.
    expect(find.text('Send a new code'), findsNothing);
    await tester.pump(const Duration(seconds: 61));
    expect(find.text('Send a new code'), findsOneWidget);
  });

  testWidgets('a wrong code shows the server message and stays on the step', (tester) async {
    await openForm(tester, (_) => http.Response('{"ok":true}', 200));
    await tester.enterText(find.byType(TextField), '12ab34 56789');
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, '123456');
    late Map<String, dynamic> body;
    await http.runWithClient(() async {
      await tester.tap(find.text('Create account →'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }, () => MockClient((r) async {
          body = jsonDecode(r.body) as Map<String, dynamic>;
          return http.Response('{"error":"That code is wrong."}', 400);
        }));
    expect(body['code'], '123456');
    expect(body['role'], 'leaseholder');
    expect(body['member'], isTrue);
    expect(find.text('That code is wrong.'), findsOneWidget);
    expect(find.text('Check your email'), findsOneWidget);
    await tester.pump(const Duration(seconds: 61));
  });

  testWidgets('if no email goes out, the form stays put with the reason', (tester) async {
    await openForm(tester, (_) => http.Response('Cannot POST', 404));
    expect(find.text('Check your email'), findsNothing);
    expect(find.textContaining('Sign-up is unavailable'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });
}
