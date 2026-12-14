import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/services/country_service.dart';
import 'package:roost_app/services/rent_estimator_service.dart';
import 'package:roost_app/widgets/property_detail/market_price_index_card.dart';

Property _property({String country = 'KE'}) {
  return Property(
    id: 1,
    title: 'Modern Apartments',
    description: 'A lovely place to call home.',
    location: 'Kilimani, Nairobi',
    price: 60000,
    bedrooms: 2,
    type: 'RENTAL',
    landlordPhone: '+254712345678',
    available: true,
    verified: false,
    documentCount: 0,
    riskFlags: const [],
    imageUrls: const [],
    bathrooms: 1,
    managerRole: 'LANDLORD',
    country: country,
  );
}

RentEstimate _estimate({
  double percentile = 0.73,
  MarketRating rating = MarketRating.greatDeal,
  int comparableCount = 18,
  List<ValueDriver> drivers = const [
    ValueDriver(label: 'Parking', impact: '+5-10%', isPositive: true),
    ValueDriver(label: 'Missing Water Tank', impact: '-5-8%', isPositive: false),
  ],
}) {
  return RentEstimate(
    minPrice: 30000,
    medianPrice: 45000,
    maxPrice: 70000,
    rating: rating,
    percentile: percentile,
    valueDrivers: drivers,
    comparableCount: comparableCount,
  );
}

Future<void> _pumpCard(
  WidgetTester tester, {
  RentEstimate? estimate,
  Locale locale = const Locale('en'),
  String country = 'KE',
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          child: MarketPriceIndexCard(
            // A fresh State per pump, so a test can render several estimates in a row.
            key: UniqueKey(),
            property: _property(country: country),
            estimator: (_) async => estimate,
          ),
        ),
      ),
    ),
  );
  // Resolves the stubbed estimate, then lets the 900ms gauge animation finish.
  await tester.pumpAndSettle();
}

void main() {
  group('MarketPriceIndexCard currency', () {
    // The app's active country is Kenya in every test, so a listing from
    // elsewhere shows whether amounts follow the listing or the viewer.
    testWidgets("shows low, median and high in the listing's own currency", (tester) async {
      expect(CountryService.priceFor('IN', 45000), isNot(CountryService.priceFor('KE', 45000)));

      await _pumpCard(tester, estimate: _estimate(), country: 'IN');

      expect(find.text(CountryService.priceFor('IN', 30000)), findsOneWidget);
      expect(find.text(CountryService.priceFor('IN', 45000)), findsOneWidget);
      expect(find.text(CountryService.priceFor('IN', 70000)), findsOneWidget);
      expect(find.textContaining(CountryService.config.currencySymbol), findsNothing);
    });
  });

  group('MarketPriceIndexCard headings', () {
    testWidgets('the card title and the value drivers title are headings', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpCard(tester, estimate: _estimate());

      expect(
        tester.getSemantics(find.bySemanticsLabel('Market Price Analysis')),
        isSemantics(label: 'Market Price Analysis', isHeader: true),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Value drivers')),
        isSemantics(label: 'Value drivers', isHeader: true),
      );
      handle.dispose();
    });

    testWidgets('the title is a heading in the not-enough-data state too', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpCard(tester, estimate: null);

      expect(
        tester.getSemantics(find.bySemanticsLabel('Market Price Analysis')),
        isSemantics(label: 'Market Price Analysis', isHeader: true),
      );
      handle.dispose();
    });
  });

  group('MarketPriceIndexCard rating', () {
    testWidgets('the decorative emoji is not announced, the rating label is', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpCard(tester, estimate: _estimate(rating: MarketRating.greatDeal));

      expect(find.text('🔥'), findsOneWidget);
      expect(find.bySemanticsLabel('🔥'), findsNothing);
      expect(find.bySemanticsLabel('Great Deal'), findsOneWidget);
      handle.dispose();
    });
  });

  group('MarketPriceIndexCard price gauge', () {
    testWidgets('is one sentence saying how many comparable listings are priced at or below this one', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pumpCard(tester, estimate: _estimate(percentile: 0.73));

      expect(
        find.bySemanticsLabel('Price position: 73% of comparable listings are priced at or below this one.'),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('its pin text and end labels are drawn but not read out as separate stops', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpCard(tester, estimate: _estimate(percentile: 0.73));

      expect(find.text('Lower'), findsOneWidget);
      expect(find.text('Neighborhood Average'), findsOneWidget);
      expect(find.text('Higher'), findsOneWidget);
      expect(find.bySemanticsLabel('Lower'), findsNothing);
      expect(find.bySemanticsLabel('Neighborhood Average'), findsNothing);
      expect(find.bySemanticsLabel('Higher'), findsNothing);
      expect(find.bySemanticsLabel('PRICE POSITION'), findsNothing);
      expect(find.bySemanticsLabel('Price position'), findsNothing);
      handle.dispose();
    });

    testWidgets('is localized to Swahili', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpCard(tester, estimate: _estimate(percentile: 0.73), locale: const Locale('sw'));

      expect(
        find.bySemanticsLabel('Nafasi ya bei: asilimia 73 ya mali zinazofanana zina bei sawa au chini ya hii.'),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('MarketPriceIndexCard stat chips and drivers', () {
    testWidgets('each stat chip reads its label and value as one item', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpCard(tester, estimate: _estimate());

      expect(find.bySemanticsLabel(RegExp(r'^Low\s+.*30,000$')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^Median\s+.*45,000$')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^High\s+.*70,000$')), findsOneWidget);
      // The bare words are no longer stops of their own.
      expect(find.bySemanticsLabel('Low'), findsNothing);
      expect(find.bySemanticsLabel('Median'), findsNothing);
      expect(find.bySemanticsLabel('High'), findsNothing);
      handle.dispose();
    });

    testWidgets('each value driver reads its label and signed impact as one item', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpCard(tester, estimate: _estimate());

      expect(find.bySemanticsLabel(RegExp(r'^Parking\s+\+5-10%$')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^Missing Water Tank\s+-5-8%$')), findsOneWidget);
      expect(find.bySemanticsLabel('Parking'), findsNothing);
      expect(find.bySemanticsLabel('+5-10%'), findsNothing);
      handle.dispose();
    });

    testWidgets('no value drivers section when there are none', (tester) async {
      await _pumpCard(tester, estimate: _estimate(drivers: const []));

      expect(find.text('VALUE DRIVERS'), findsNothing);
    });
  });

  group('MarketPriceIndexCard pin text', () {
    testWidgets('is a plain percentage, never an English ordinal', (tester) async {
      await _pumpCard(tester, estimate: _estimate(percentile: 0.73));

      expect(find.text('73%'), findsOneWidget);
      expect(find.text('73th'), findsNothing);
    });

    testWidgets('1, 2 and 3 no longer read as "1th", "2th", "3th"', (tester) async {
      for (final pct in const [1, 2, 3, 21]) {
        await _pumpCard(tester, estimate: _estimate(percentile: pct / 100));
        expect(find.text('$pct%'), findsOneWidget);
        expect(find.text('${pct}th'), findsNothing);
      }
    });
  });

  group('MarketPriceIndexCard text', () {
    testWidgets('shows the English title, comps badge, gauge labels and chips', (tester) async {
      await _pumpCard(tester, estimate: _estimate());

      expect(find.text('Market Price Analysis'), findsOneWidget);
      expect(find.text('18 comps'), findsOneWidget);
      expect(find.text('PRICE POSITION'), findsOneWidget);
      expect(find.text('VALUE DRIVERS'), findsOneWidget);
      expect(find.text('Low'), findsOneWidget);
      expect(find.text('Median'), findsOneWidget);
      expect(find.text('High'), findsOneWidget);
    });

    testWidgets('a single comparable reads "1 comp"', (tester) async {
      await _pumpCard(tester, estimate: _estimate(comparableCount: 1));

      expect(find.text('1 comp'), findsOneWidget);
    });

    testWidgets('each rating has its own English title and explanation', (tester) async {
      const expected = {
        MarketRating.greatDeal: ('Great Deal', 'This rent is below the area median — strong value for tenants.'),
        MarketRating.fairPrice: ('Fair Market Price', 'This rent aligns with comparable listings in the neighborhood.'),
        MarketRating.aboveMarket: ('Above Average', 'This rent is above most comparables — premium positioning.'),
      };
      for (final entry in expected.entries) {
        await _pumpCard(tester, estimate: _estimate(rating: entry.key));
        expect(find.text(entry.value.$1), findsOneWidget, reason: '${entry.key}');
        expect(find.text(entry.value.$2), findsOneWidget, reason: '${entry.key}');
      }
    });

    testWidgets('the not-enough-data message is localized', (tester) async {
      await _pumpCard(tester, estimate: null);
      expect(
        find.text('Not enough comparable listings in this area yet to generate a market estimate.'),
        findsOneWidget,
      );

      await _pumpCard(tester, estimate: null, locale: const Locale('sw'));
      expect(find.text('Uchambuzi wa Bei ya Soko'), findsOneWidget);
      expect(
        find.text('Bado hakuna mali za kutosha zinazofanana katika eneo hili kutoa makadirio ya soko.'),
        findsOneWidget,
      );
      expect(find.text('Market Price Analysis'), findsNothing);
    });

    testWidgets('everything the app owns is Swahili; backend driver text is kept as sent', (tester) async {
      await _pumpCard(tester, estimate: _estimate(), locale: const Locale('sw'));

      expect(find.text('Uchambuzi wa Bei ya Soko'), findsOneWidget);
      expect(find.text('mali 18 za kulinganisha'), findsOneWidget);
      expect(find.text('Ofa Nzuri Sana'), findsOneWidget);
      expect(find.text('Kodi hii iko chini ya wastani wa eneo — thamani kubwa kwa wapangaji.'), findsOneWidget);
      expect(find.text('NAFASI YA BEI'), findsOneWidget);
      expect(find.text('Chini zaidi'), findsOneWidget);
      expect(find.text('Wastani wa Mtaa'), findsOneWidget);
      expect(find.text('Juu zaidi'), findsOneWidget);
      expect(find.text('Chini'), findsOneWidget);
      expect(find.text('Kati'), findsOneWidget);
      expect(find.text('Juu'), findsOneWidget);
      expect(find.text('VICHOCHEO VYA THAMANI'), findsOneWidget);
      // Driver names and impacts come from the backend.
      expect(find.text('Parking'), findsOneWidget);

      expect(find.text('Great Deal'), findsNothing);
      expect(find.text('Neighborhood Average'), findsNothing);
      expect(find.text('18 comps'), findsNothing);
      expect(find.text('VALUE DRIVERS'), findsNothing);
    });

    testWidgets('the heading and chips are read in Swahili by a screen reader', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpCard(tester, estimate: _estimate(), locale: const Locale('sw'));

      expect(
        tester.getSemantics(find.bySemanticsLabel('Vichocheo vya thamani')),
        isSemantics(label: 'Vichocheo vya thamani', isHeader: true),
      );
      expect(find.bySemanticsLabel(RegExp(r'^Chini\s+.*30,000$')), findsOneWidget);
      handle.dispose();
    });
  });
}
