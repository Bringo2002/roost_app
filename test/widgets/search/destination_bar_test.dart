import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/models/place.dart';
import 'package:roost_app/widgets/search/destination_bar.dart';

void main() {
  const london = Place(
    name: 'London, Greater London, England, United Kingdom',
    latitude: 51.5072,
    longitude: -0.1276,
  );

  Widget host({
    Place? destination,
    bool hasCurrentLocation = true,
    VoidCallback? onTap,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: DestinationBar(
          destination: destination,
          hasCurrentLocation: hasCurrentLocation,
          onTap: onTap ?? () {},
        ),
      ),
    );
  }

  testWidgets('names the chosen place', (tester) async {
    await tester.pumpWidget(host(destination: london));

    expect(
      find.text('Searching in London, Greater London, England, United Kingdom'),
      findsOneWidget,
    );
  });

  testWidgets('follows the user when no place was chosen', (tester) async {
    await tester.pumpWidget(host());

    expect(find.text('Searching near you'), findsOneWidget);
  });

  testWidgets(
    'asks the user to choose when there is no place and no location',
    (tester) async {
      await tester.pumpWidget(host(hasCurrentLocation: false));

      expect(find.text('Choose where to search'), findsOneWidget);
    },
  );

  testWidgets('the chosen place wins over the current location', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(destination: london, hasCurrentLocation: true),
    );

    expect(find.text('Searching near you'), findsNothing);
    expect(find.textContaining('Searching in London'), findsOneWidget);
  });

  testWidgets('tapping it calls onTap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(host(onTap: () => taps++));

    await tester.tap(find.byType(DestinationBar));

    expect(taps, 1);
  });

  testWidgets('a long place name is cut off rather than overflowing', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 180,
            child: DestinationBar(
              destination: london,
              hasCurrentLocation: true,
              onTap: () {},
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });
}
