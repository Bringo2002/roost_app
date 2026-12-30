import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/widgets/property_detail/nearby_facilities_section.dart';
import 'package:roost_app/widgets/property_detail/nearby_facility_chip.dart';

NearbyFacility _facility(String name, String category, double distanceMeters) {
  return NearbyFacility(
    name: name,
    category: category,
    distanceMeters: distanceMeters,
    latitude: -1.2,
    longitude: 36.9,
  );
}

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
    expect(find.byType(NearbyFacilityChip), findsNWidgets(3));
  });

  testWidgets('keeps the order it was given', (tester) async {
    await tester.pumpWidget(_host(NearbyFacilitiesSection(facilities: places)));

    final tops = [
      for (final name in ['Thawabu Primary', 'Cleanshelf', 'K-Mall Komarock'])
        tester.getTopLeft(find.text(name)).dy,
    ];
    expect(tops, orderedEquals([...tops]..sort()));
  });

  testWidgets('draws nothing for an empty list', (tester) async {
    await tester.pumpWidget(_host(const NearbyFacilitiesSection(facilities: [])));

    expect(find.text('Nearby'), findsNothing);
    expect(find.byType(NearbyFacilityChip), findsNothing);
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
