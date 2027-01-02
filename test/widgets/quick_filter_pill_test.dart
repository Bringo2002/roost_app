import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/widgets/search/quick_filter_icon.dart';
import 'package:roost_app/widgets/search/quick_filter_pill.dart';

void main() {
  Widget host(Widget child) => MaterialApp(home: Scaffold(body: Center(child: child)));

  testWidgets('shows the icon and label and reports taps', (tester) async {
    var taps = 0;
    await tester.pumpWidget(host(QuickFilterPill(
      icon: QuickFilterIcon.shield,
      label: 'Verified',
      selected: false,
      onTap: () => taps++,
    )));

    expect(find.text('Verified'), findsOneWidget);
    expect(
      find.byWidgetPredicate((widget) =>
          widget is CustomPaint && widget.painter is QuickFilterIconPainter),
      findsOneWidget,
    );

    await tester.tap(find.byType(QuickFilterPill));
    expect(taps, 1);
  });

  testWidgets('announces the selected state to screen readers', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(host(QuickFilterPill(
      icon: QuickFilterIcon.home,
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
      icon: QuickFilterIcon.pin,
      label: 'On-site Verified',
      selected: false,
      onTap: () {},
    )));
    expect(tester.getSize(find.byType(QuickFilterPill)).height, greaterThanOrEqualTo(44));
  });

  Widget pill({required bool selected}) => host(QuickFilterPill(
        icon: QuickFilterIcon.shield,
        label: 'Verified',
        selected: selected,
        onTap: () {},
      ));

  double labelTop(WidgetTester tester) =>
      tester.getTopLeft(find.text('Verified')).dy;

  testWidgets('sinks when selected without changing height', (tester) async {
    await tester.pumpWidget(pill(selected: false));
    final raisedTop = labelTop(tester);
    final height = tester.getSize(find.byType(QuickFilterPill)).height;

    await tester.pumpWidget(pill(selected: true));
    await tester.pumpAndSettle();

    expect(labelTop(tester), raisedTop + QuickFilterPill.depth);
    expect(tester.getSize(find.byType(QuickFilterPill)).height, height);
  });

  testWidgets('sinks while held and rises on release', (tester) async {
    await tester.pumpWidget(pill(selected: false));
    final raisedTop = labelTop(tester);

    final gesture =
        await tester.startGesture(tester.getCenter(find.text('Verified')));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));
    expect(labelTop(tester), raisedTop + QuickFilterPill.depth);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(labelTop(tester), raisedTop);
  });
}
