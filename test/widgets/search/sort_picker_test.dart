import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/utils/search_sort_params.dart';
import 'package:roost_app/widgets/search/sort_picker.dart';

void main() {
  Widget host({
    required SearchSort selected,
    bool hasPosition = true,
    ValueChanged<SearchSort>? onChanged,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: SortPicker(
          selected: selected,
          hasPosition: hasPosition,
          onChanged: onChanged ?? (_) {},
        ),
      ),
    );
  }

  bool isSelected(WidgetTester tester, String label) {
    return tester
        .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label))
        .selected;
  }

  testWidgets('offers every order and marks only the selected one', (
    tester,
  ) async {
    await tester.pumpWidget(host(selected: SearchSort.recommended));

    for (final label in [
      'Nearest',
      'Recommended',
      'Newest',
      'Price: low to high',
      'Price: high to low',
    ]) {
      expect(find.widgetWithText(ChoiceChip, label), findsOneWidget);
    }
    expect(isSelected(tester, 'Recommended'), isTrue);
    expect(isSelected(tester, 'Nearest'), isFalse);
    expect(isSelected(tester, 'Newest'), isFalse);
    expect(isSelected(tester, 'Price: low to high'), isFalse);
    expect(isSelected(tester, 'Price: high to low'), isFalse);
  });

  testWidgets('tapping a chip reports that order', (tester) async {
    final chosen = <SearchSort>[];
    await tester.pumpWidget(
      host(selected: SearchSort.nearest, onChanged: chosen.add),
    );

    await tester.tap(find.text('Price: low to high'));
    await tester.tap(find.text('Price: high to low'));
    await tester.tap(find.text('Newest'));

    expect(chosen, [
      SearchSort.priceLow,
      SearchSort.priceHigh,
      SearchSort.newest,
    ]);
  });

  testWidgets('without a position there is no Nearest, and Newest stands in', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(selected: SearchSort.nearest, hasPosition: false),
    );

    expect(find.widgetWithText(ChoiceChip, 'Nearest'), findsNothing);
    expect(isSelected(tester, 'Newest'), isTrue);
  });

  testWidgets('without a position an explicit order is still shown as chosen', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(selected: SearchSort.priceHigh, hasPosition: false),
    );

    expect(isSelected(tester, 'Price: high to low'), isTrue);
    expect(isSelected(tester, 'Newest'), isFalse);
  });
}
