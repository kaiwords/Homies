import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:homies_mobile/screens/leaseholder_onboarding.dart';
import 'package:homies_mobile/state/app_state.dart';
import 'package:homies_mobile/theme.dart';

void main() {
  setUpAll(() => initializeDateFormatting('en_AU'));

  testWidgets('invite email sits above the role choice on a small phone',
      (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: buildHomiesTheme(),
      home: HomiesScope(
        state: HomiesState(),
        child: const LeaseholderOnboardingScreen(),
      ),
    ));
    await tester.pumpAndSettle();

    Future<void> tap(Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    for (var step = 0; step < 5; step++) {
      if (step == 4) await tap(find.byType(Checkbox).first);
      await tap(find.text('Continue →'));
    }
    // Only this step's layout is under test.
    tester.takeException();
    expect(find.text('Invite your housemates'), findsOneWidget);

    await tap(find.text('+ Another invite'));
    expect(find.byType(TextField), findsNWidgets(2));
    for (var i = 0; i < 2; i++) {
      expect(
        tester.getBottomLeft(find.byType(TextField).at(i)).dy,
        lessThan(tester.getTopLeft(find.text('Tenant').at(i)).dy),
      );
    }

    await tap(find.text('Co-leaseholder').first);
    await tap(find.byTooltip('Remove invite').first);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byTooltip('Remove invite'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
