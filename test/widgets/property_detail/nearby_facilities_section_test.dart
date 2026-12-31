import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/widgets/property_detail/nearby_facilities_section.dart';
import 'package:roost_app/widgets/property_detail/nearby_facility_row.dart';

NearbyFacility _facility(String name, String category, double distanceMeters) {
  return NearbyFacility(
    name: name,
    category: category,
    distanceMeters: distanceMeters,
    latitude: -1.2,
    longitude: 36.9,
  );
}

/// [n] places, listed farthest first, so a cap that keeps the wrong end shows.
List<NearbyFacility> _many(int n) => [
      for (var i = 0; i < n; i++) _facility('Place $i', 'mall', (n - i) * 100.0),
    ];

Widget _host(Widget child, {Locale locale = const Locale('en')}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

void main() {
  final places = [
    _facility('Thawabu Primary', 'school', 154),
    _facility('Cleanshelf', 'supermarket', 1300),
    _facility('K-Mall Komarock', 'mall', 1700),
  ];

  testWidgets('shows the title, the explainer and one row per place', (tester) async {
    await tester.pumpWidget(_host(NearbyFacilitiesSection(facilities: places)));

    expect(find.text('Nearby'), findsOneWidget);
    expect(find.text('Places around this property'), findsOneWidget);
    expect(find.byType(NearbyFacilityRow), findsNWidgets(3));
  });

  testWidgets('lists the nearest first, whatever order it was given', (tester) async {
    final unsorted = [
      _facility('K-Mall Komarock', 'mall', 1700),
      _facility('Thawabu Primary', 'school', 154),
      _facility('Cleanshelf', 'supermarket', 1300),
    ];
    await tester.pumpWidget(_host(NearbyFacilitiesSection(facilities: unsorted)));

    final tops = [
      for (final name in ['Thawabu Primary', 'Cleanshelf', 'K-Mall Komarock'])
        tester.getTopLeft(find.text(name)).dy,
    ];
    expect(tops, orderedEquals([...tops]..sort()));
  });

  group('long lists', () {
    testWidgets('show the nearest five and fold the rest behind Show all', (tester) async {
      await tester.pumpWidget(_host(NearbyFacilitiesSection(facilities: _many(7))));

      expect(find.byType(NearbyFacilityRow), findsNWidgets(5));
      expect(find.text('Place 6'), findsOneWidget);
      expect(find.text('Place 0'), findsNothing);
      expect(find.text('Place 1'), findsNothing);
      expect(find.text('Show all 7'), findsOneWidget);
    });

    testWidgets('Show all reveals every place and Show fewer folds them again', (tester) async {
      await tester.pumpWidget(_host(NearbyFacilitiesSection(facilities: _many(7))));

      await tester.ensureVisible(find.text('Show all 7'));
      await tester.tap(find.text('Show all 7'));
      await tester.pump();
      expect(find.byType(NearbyFacilityRow), findsNWidgets(7));
      expect(find.text('Place 0'), findsOneWidget);

      await tester.ensureVisible(find.text('Show fewer'));
      await tester.tap(find.text('Show fewer'));
      await tester.pump();
      expect(find.byType(NearbyFacilityRow), findsNWidgets(5));
      expect(find.text('Show all 7'), findsOneWidget);
    });

    testWidgets('of exactly five have no button', (tester) async {
      await tester.pumpWidget(_host(NearbyFacilitiesSection(facilities: _many(5))));

      expect(find.byType(NearbyFacilityRow), findsNWidgets(5));
      expect(find.byIcon(Icons.expand_more_rounded), findsNothing);
    });
  });

  testWidgets('draws nothing for an empty list', (tester) async {
    await tester.pumpWidget(_host(const NearbyFacilitiesSection(facilities: [])));

    expect(find.text('Nearby'), findsNothing);
    expect(find.byType(NearbyFacilityRow), findsNothing);
  });

  testWidgets('is localized to Swahili', (tester) async {
    await tester.pumpWidget(_host(
      NearbyFacilitiesSection(facilities: places),
      locale: const Locale('sw'),
    ));

    expect(find.text('Karibu'), findsOneWidget);
    expect(find.text('Maeneo yanayozunguka mali hii'), findsOneWidget);
  });

  testWidgets('the title is announced as a heading', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_host(NearbyFacilitiesSection(facilities: places)));

    expect(
      tester.getSemantics(find.bySemanticsLabel('Nearby')),
      isSemantics(label: 'Nearby', isHeader: true),
    );
    handle.dispose();
  });
}
