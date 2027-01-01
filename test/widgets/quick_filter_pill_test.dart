import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/widgets/search/quick_filter_pill.dart';

void main() {
  Widget host(Widget child) => MaterialApp(home: Scaffold(body: Center(child: child)));

  testWidgets('shows the image and label and reports taps', (tester) async {
    var taps = 0;
    await tester.pumpWidget(host(QuickFilterPill(
      assetPath: 'assets/quick_filters/verified.png',
      label: 'Verified',
      selected: false,
      onTap: () => taps++,
    )));

    expect(find.text('Verified'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);

    await tester.tap(find.byType(QuickFilterPill));
    expect(taps, 1);
  });

  testWidgets('announces the selected state to screen readers', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(host(QuickFilterPill(
      assetPath: 'assets/quick_filters/all_rentals.png',
      label: 'All Rentals',
      selected: true,
      onTap: () {},
    )));

    final node = tester.getSemantics(find.byType(QuickFilterPill));
    expect(node.label, 'All Rentals');
    expect(node.flagsCollection.isSelected, isNotNull);
    handle.dispose();
  });

  testWidgets('keeps a tap target at least 44 high', (tester) async {
    await tester.pumpWidget(host(QuickFilterPill(
      assetPath: 'assets/quick_filters/gps_confirmed.png',
      label: 'GPS Confirmed',
      selected: false,
      onTap: () {},
    )));
    expect(tester.getSize(find.byType(QuickFilterPill)).height, greaterThanOrEqualTo(44));
  });

  Widget pill({required bool selected}) => host(QuickFilterPill(
        assetPath: 'assets/quick_filters/verified.png',
        label: 'Verified',
        selected: selected,
        onTap: () {},
      ));

  double sunk(WidgetTester tester) => tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((paint) => paint.painter)
      .whereType<PillSurfacePainter>()
      .single
      .sunk;

  testWidgets('is pressed in when selected, without changing size',
      (tester) async {
    await tester.pumpWidget(pill(selected: false));
    expect(sunk(tester), 0);
    final height = tester.getSize(find.byType(QuickFilterPill)).height;

    await tester.pumpWidget(pill(selected: true));
    await tester.pumpAndSettle();

    expect(sunk(tester), 1);
    expect(tester.getSize(find.byType(QuickFilterPill)).height, height);
  });

  testWidgets('is pressed in while held and rises on release', (tester) async {
    await tester.pumpWidget(pill(selected: false));

    final gesture =
        await tester.startGesture(tester.getCenter(find.text('Verified')));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));
    expect(sunk(tester), 1);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(sunk(tester), 0);
  });
}
