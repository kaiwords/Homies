import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:homies_mobile/theme.dart';
import 'package:homies_mobile/widgets/ui_kit.dart';

Widget _host(Widget child, {double width = 358, double textScale = 1}) =>
    MaterialApp(
      theme: buildHomiesTheme(),
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    );

Segment<String> _segment(List<String> options, {ValueChanged<String>? onTap}) =>
    Segment<String>(
      options: options,
      value: options.first,
      labelFor: (v) => v,
      onChanged: onTap ?? (_) {},
    );

void main() {
  testWidgets('options fill a full-width bar with no gap at the end',
      (tester) async {
    String? tapped;
    await tester.pumpWidget(_host(
      _segment(['Upcoming', 'Schedules · 2', 'History · 3'],
          onTap: (v) => tapped = v),
    ));

    final bar = tester.getRect(find.byType(Segment<String>));
    final last = tester.getRect(find.byType(InkWell).last);
    expect(bar.width, 358);
    expect(bar.right - last.right, lessThanOrEqualTo(1)); // just the border

    final widths = [
      for (final e in find.byType(InkWell).evaluate()) e.size!.width,
    ];
    expect(widths.every((w) => (w - widths.first).abs() < 0.01), isTrue);

    // The far right edge used to be dead space.
    await tester.tapAt(Offset(bar.right - 6, bar.center.dy));
    expect(tapped, 'History · 3');
  });

  testWidgets('hugs its labels when the parent does not stretch it',
      (tester) async {
    await tester.pumpWidget(_host(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _segment(['Tenant', 'Admin']),
          Row(children: [_segment(['Tenant', 'Admin']), const Spacer()]),
        ],
      ),
    ));
    expect(tester.takeException(), isNull);
    for (final e in find.byType(Segment<String>).evaluate()) {
      expect(e.size!.width, lessThan(300));
    }
  });

  testWidgets('long labels fit a small phone with large text', (tester) async {
    await tester.pumpWidget(_host(
      _segment(['Equal', 'Prorated', 'Percentage', 'Custom']),
      width: 288,
      textScale: 1.6,
    ));
    expect(tester.takeException(), isNull);
  });
}
