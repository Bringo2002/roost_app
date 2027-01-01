import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/models/place.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/widgets/search/destination_picker_sheet.dart';

void main() {
  const london = Place(
    name: 'London, Greater London, England, United Kingdom',
    latitude: 51.5072,
    longitude: -0.1276,
  );
  const ontario = Place(
    name: 'London, Ontario, Canada',
    latitude: 42.9849,
    longitude: -81.2453,
  );
  const nairobi = Place(
    name: 'Nairobi, Kenya',
    latitude: -1.2921,
    longitude: 36.8219,
  );

  /// A page with a button that opens the picker; what the user chose (null
  /// for dismissed) is added to [chosen] when the sheet closes.
  Widget host({
    required bool hasDestination,
    required PlaceSearcher search,
    required List<DestinationChoice?> chosen,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () async {
                chosen.add(
                  await showDestinationPicker(
                    context,
                    hasDestination: hasDestination,
                    search: search,
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> submit(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
  }

  testWidgets('starts with a hint and does not offer "current location" '
      'when none was chosen', (tester) async {
    await tester.pumpWidget(
      host(hasDestination: false, search: (_) async => [], chosen: []),
    );
    await open(tester);

    expect(
      find.text('Search for a city, neighbourhood or country.'),
      findsOneWidget,
    );
    expect(find.text('Use my current location'), findsNothing);
  });

  testWidgets('with a destination chosen, "Use my current location" returns '
      'to it', (tester) async {
    final chosen = <DestinationChoice?>[];
    await tester.pumpWidget(
      host(hasDestination: true, search: (_) async => [], chosen: chosen),
    );
    await open(tester);

    await tester.tap(find.text('Use my current location'));
    await tester.pumpAndSettle();

    expect(chosen.single, isNotNull);
    expect(chosen.single!.place, isNull);
  });

  testWidgets('submitting shows the places, and tapping one chooses it', (
    tester,
  ) async {
    final chosen = <DestinationChoice?>[];
    await tester.pumpWidget(
      host(
        hasDestination: false,
        search: (_) async => [london, ontario],
        chosen: chosen,
      ),
    );
    await open(tester);

    await submit(tester, 'London');
    await tester.pump();

    expect(find.text(london.name), findsOneWidget);
    expect(find.text(ontario.name), findsOneWidget);

    await tester.tap(find.text(ontario.name));
    await tester.pumpAndSettle();

    expect(chosen.single!.place, ontario);
  });

  testWidgets('shows a spinner while searching, then the results', (
    tester,
  ) async {
    final answer = Completer<List<Place>>();
    await tester.pumpWidget(
      host(hasDestination: false, search: (_) => answer.future, chosen: []),
    );
    await open(tester);

    await submit(tester, 'London');

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    answer.complete([london]);
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text(london.name), findsOneWidget);
  });

  testWidgets('searches for the trimmed text', (tester) async {
    final queries = <String>[];
    await tester.pumpWidget(
      host(
        hasDestination: false,
        search: (q) async {
          queries.add(q);
          return [];
        },
        chosen: [],
      ),
    );
    await open(tester);

    await submit(tester, '  Kilimani  ');
    await tester.pump();

    expect(queries, ['Kilimani']);
  });

  testWidgets('says so when nothing matches', (tester) async {
    await tester.pumpWidget(
      host(hasDestination: false, search: (_) async => [], chosen: []),
    );
    await open(tester);

    await submit(tester, 'Nowhereville');
    await tester.pump();

    expect(
      find.textContaining('No places found for “Nowhereville”'),
      findsOneWidget,
    );
  });

  testWidgets("shows the server's reason on failure, and Try again retries", (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      host(
        hasDestination: false,
        search: (_) async {
          calls++;
          if (calls == 1) {
            throw ApiException(
              'Place search is busy. Please try again in a moment.',
              statusCode: 503,
            );
          }
          return [nairobi];
        },
        chosen: [],
      ),
    );
    await open(tester);

    await submit(tester, 'Nairobi');
    await tester.pump();

    expect(
      find.text('Place search is busy. Please try again in a moment.'),
      findsOneWidget,
    );
    expect(find.text('Try again'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pump();
    await tester.pump();

    expect(calls, 2);
    expect(find.text(nairobi.name), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('an unexpected failure shows a friendly message, not its text', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        hasDestination: false,
        search: (_) async => throw StateError('internal detail'),
        chosen: [],
      ),
    );
    await open(tester);

    await submit(tester, 'Nairobi');
    await tester.pump();

    expect(find.textContaining('internal detail'), findsNothing);
    expect(find.textContaining("Couldn't search right now"), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('text that is too short is not searched for', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      host(
        hasDestination: false,
        search: (_) async {
          calls++;
          return [];
        },
        chosen: [],
      ),
    );
    await open(tester);

    await submit(tester, ' a ');
    await tester.pump();

    expect(calls, 0);
    expect(find.text('Type at least 2 characters.'), findsOneWidget);
  });

  testWidgets('a slow answer to an earlier search never replaces a newer one', (
    tester,
  ) async {
    final first = Completer<List<Place>>();
    final second = Completer<List<Place>>();
    final pending = [first, second];
    await tester.pumpWidget(
      host(
        hasDestination: false,
        search: (_) => pending.removeAt(0).future,
        chosen: [],
      ),
    );
    await open(tester);

    await submit(tester, 'Lon');
    await submit(tester, 'Nairobi');
    second.complete([nairobi]);
    await tester.pump();
    expect(find.text(nairobi.name), findsOneWidget);

    first.complete([london]);
    await tester.pump();

    expect(find.text(nairobi.name), findsOneWidget);
    expect(find.text(london.name), findsNothing);
  });

  testWidgets('the close button dismisses without choosing', (tester) async {
    final chosen = <DestinationChoice?>[];
    await tester.pumpWidget(
      host(hasDestination: true, search: (_) async => [], chosen: chosen),
    );
    await open(tester);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    expect(chosen, [null]);
  });
}
