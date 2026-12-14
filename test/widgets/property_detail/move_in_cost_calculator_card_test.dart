import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/services/country_service.dart';
import 'package:roost_app/widgets/property_detail/move_in_cost_calculator_card.dart';

Property _property({
  double waterFee = 0,
  double garbageFee = 0,
  double serviceCharge = 0,
  String electricityType = 'tokens',
  int depositMonths = 1,
  String country = 'KE',
}) {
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
    waterFee: waterFee,
    garbageFee: garbageFee,
    serviceCharge: serviceCharge,
    electricityType: electricityType,
    depositMonths: depositMonths,
    country: country,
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
  TestWidgetsFlutterBinding.ensureInitialized();

  // Tabs and the copy button fire haptics, and copying writes the clipboard;
  // give the platform channel a handler that records what was copied.
  String? copied;
  setUp(() {
    copied = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  group('MoveInCostCalculatorCard semantics', () {
    testWidgets('announces the final total at once, while the figure is still animating', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final property = _property();
      final symbol = CountryService.config.currencySymbol;
      final total = NumberFormat('#,##0', 'en_US').format(property.totalInitialMoveInCost);

      // First frame only: the visible figure starts at 80% of the total and
      // animates up, but the exposed value must already be the final one.
      await tester.pumpWidget(_host(MoveInCostCalculatorCard(property: property)));

      expect(find.bySemanticsLabel('$symbol $total'), findsOneWidget);
      handle.dispose();
    });
  });

  group('MoveInCostCalculatorCard currency', () {
    // The app's active country is Kenya in every test, so a listing from
    // elsewhere shows whether amounts follow the listing or the viewer.
    testWidgets("shows amounts in the listing's own currency, not the viewer's", (tester) async {
      final inKenya = CountryService.priceFor('KE', 1500);
      final inIndia = CountryService.priceFor('IN', 1500);
      expect(inIndia, isNot(inKenya), reason: 'the two currencies must differ for this test to mean anything');

      await tester.pumpWidget(
        _host(MoveInCostCalculatorCard(property: _property(waterFee: 1500, country: 'IN'))),
      );

      expect(find.text(inIndia), findsOneWidget);
      expect(find.text(inKenya), findsNothing);
      expect(find.textContaining(CountryService.config.currencySymbol), findsNothing);
    });

    testWidgets("the copied summary is in the listing's currency too", (tester) async {
      await tester.pumpWidget(
        _host(MoveInCostCalculatorCard(property: _property(waterFee: 1500, country: 'IN'))),
      );

      await tester.tap(find.byIcon(Icons.copy_rounded));
      await tester.pump();

      expect(copied, contains(CountryService.priceFor('IN', 60000)));
      expect(copied, isNot(contains(CountryService.config.currencySymbol)));
    });
  });

  group('MoveInCostCalculatorCard text', () {
    testWidgets('shows the English header, tabs and line items', (tester) async {
      await tester.pumpWidget(
        _host(MoveInCostCalculatorCard(property: _property(waterFee: 1500, depositMonths: 2))),
      );

      expect(find.text('Move-in calculator'), findsOneWidget);
      expect(find.text('Rent, deposit & recurring fees'), findsOneWidget);
      expect(find.text('Move-in'), findsOneWidget);
      expect(find.text('6 months'), findsOneWidget);
      expect(find.text('1 year'), findsOneWidget);
      expect(find.text('TOTAL INITIAL MOVE-IN CAPITAL'), findsOneWidget);
      expect(find.text('initial total'), findsOneWidget);
      expect(find.text('ITEMIZED BREAKDOWN'), findsOneWidget);
      expect(find.text("1st Month's Rent"), findsOneWidget);
      expect(find.text('Security deposit'), findsOneWidget);
      expect(find.text('2mo deposit · one-time · refundable'), findsOneWidget);
      expect(find.text('Water & sewage'), findsOneWidget);
      expect(find.text('Prepaid tokens · not in total'), findsOneWidget);
      expect(find.text('Usage-based'), findsOneWidget);
      expect(find.text('Excludes electricity (usage-based)'), findsOneWidget);
    });

    testWidgets('a fee the landlord left blank reads Not specified; a set fee shows its amount', (tester) async {
      final symbol = CountryService.config.currencySymbol;
      await tester.pumpWidget(
        _host(MoveInCostCalculatorCard(property: _property(waterFee: 1500))),
      );

      // Garbage and service charge are blank.
      expect(find.text('Not specified'), findsNWidgets(2));
      expect(find.text('$symbol 1,500'), findsOneWidget);
    });

    testWidgets('included electricity says so and is not dimmed as usage-based', (tester) async {
      await tester.pumpWidget(
        _host(MoveInCostCalculatorCard(property: _property(electricityType: 'included'))),
      );

      expect(find.text('Included in rent'), findsOneWidget);
      expect(find.text('Included'), findsOneWidget);
      expect(find.text('Usage-based'), findsNothing);
    });

    testWidgets('the 6 and 12 month tabs relabel the total and rent rows', (tester) async {
      await tester.pumpWidget(_host(MoveInCostCalculatorCard(property: _property())));

      await tester.tap(find.text('6 months'));
      await tester.pumpAndSettle();
      expect(find.text('PROJECTED 6-MONTH TOTAL'), findsOneWidget);
      expect(find.text('over 6 months'), findsOneWidget);
      expect(find.text("6 Months' Rent"), findsOneWidget);

      await tester.tap(find.text('1 year'));
      await tester.pumpAndSettle();
      expect(find.text('PROJECTED 12-MONTH TOTAL'), findsOneWidget);
      expect(find.text("12 Months' Rent"), findsOneWidget);
    });

    testWidgets('everything is Swahili, with no English left behind', (tester) async {
      await tester.pumpWidget(
        _host(MoveInCostCalculatorCard(property: _property(waterFee: 1500)), locale: const Locale('sw')),
      );

      expect(find.text('Kikokotoo cha kuhamia'), findsOneWidget);
      expect(find.text('Kuhamia'), findsOneWidget);
      expect(find.text('Miezi 6'), findsOneWidget);
      expect(find.text('Mwaka 1'), findsOneWidget);
      expect(find.text('JUMLA YA MTAJI WA KUHAMIA'), findsOneWidget);
      expect(find.text('ORODHA YA GHARAMA'), findsOneWidget);
      expect(find.text('Kodi ya Mwezi wa 1'), findsOneWidget);
      expect(find.text('Amana ya usalama'), findsOneWidget);
      expect(find.text('Amana ya miezi 1 · mara moja · inarejeshwa'), findsOneWidget);
      expect(find.text('Haijatajwa'), findsNWidgets(2));
      expect(find.text('Kulingana na matumizi'), findsOneWidget);
      expect(find.text('Move-in calculator'), findsNothing);
      expect(find.text('Not specified'), findsNothing);
      expect(find.text('Security deposit'), findsNothing);
    });
  });

  group('MoveInCostCalculatorCard accessibility', () {
    testWidgets('the copy icon is a named button with a 44x44 target', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(MoveInCostCalculatorCard(property: _property())));

      expect(
        tester.getSemantics(find.bySemanticsLabel('Copy cost summary')),
        isSemantics(label: 'Copy cost summary', isButton: true, hasTapAction: true),
      );
      final target = find.ancestor(
        of: find.byIcon(Icons.copy_rounded),
        matching: find.byType(GestureDetector),
      );
      expect(tester.getSize(target.first).width, greaterThanOrEqualTo(44));
      expect(tester.getSize(target.first).height, greaterThanOrEqualTo(44));
      handle.dispose();
    });

    testWidgets('each duration tab is one button named by its text, at least 44 tall', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(MoveInCostCalculatorCard(property: _property())));

      for (final label in const ['Move-in', '6 months', '1 year']) {
        expect(
          tester.getSemantics(find.bySemanticsLabel(label)),
          isSemantics(label: label, isButton: true, hasTapAction: true),
        );
        final tab = find.ancestor(of: find.text(label), matching: find.byType(AnimatedContainer));
        expect(tester.getSize(tab.first).height, greaterThanOrEqualTo(44));
      }
      handle.dispose();
    });

    testWidgets('activating a tab through semantics switches the projection', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(MoveInCostCalculatorCard(property: _property())));

      tester.semantics.tap(find.semantics.byLabel('6 months'));
      await tester.pumpAndSettle();

      expect(find.text('PROJECTED 6-MONTH TOTAL'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('the copy button label is Swahili in Swahili', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(MoveInCostCalculatorCard(property: _property()), locale: const Locale('sw')),
      );

      expect(find.bySemanticsLabel('Nakili muhtasari wa gharama'), findsOneWidget);
      expect(find.bySemanticsLabel('Copy cost summary'), findsNothing);
      handle.dispose();
    });
  });

  group('MoveInCostCalculatorCard copy summary', () {
    testWidgets('copies an English summary matching the screen and confirms with a snackbar', (tester) async {
      final symbol = CountryService.config.currencySymbol;
      final property = _property(waterFee: 1500, depositMonths: 2);
      await tester.pumpWidget(_host(MoveInCostCalculatorCard(property: property)));

      await tester.tap(find.byIcon(Icons.copy_rounded));
      await tester.pump();

      expect(find.text('Expense summary copied to clipboard! Ready to share.'), findsOneWidget);
      final text = copied!;
      expect(text, contains('Move-in Cost Breakdown for "Modern Apartments" (Kilimani, Nairobi)'));
      expect(text, contains("1st Month's Rent: $symbol 60,000"));
      expect(text, contains('Security deposit (2 months, one-time): $symbol 120,000'));
      expect(text, contains('Water & sewage: $symbol 1,500'));
      expect(text, contains('Garbage collection: Not specified'));
      expect(text, contains('Electricity: Prepaid tokens · not in total'));
      expect(text, contains('TOTAL INITIAL MOVE-IN CAPITAL'));
      expect(text, contains('Calculated via Roost App'));
    });

    testWidgets('a one-month deposit is singular', (tester) async {
      await tester.pumpWidget(_host(MoveInCostCalculatorCard(property: _property(depositMonths: 1))));

      await tester.tap(find.byIcon(Icons.copy_rounded));
      await tester.pump();

      expect(copied, contains('Security deposit (1 month, one-time)'));
    });

    testWidgets('the summary follows the selected duration', (tester) async {
      await tester.pumpWidget(_host(MoveInCostCalculatorCard(property: _property())));

      await tester.tap(find.text('6 months'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.copy_rounded));
      await tester.pump();

      expect(copied, contains("6 Months' Rent"));
      expect(copied, contains('PROJECTED 6-MONTH TOTAL'));
    });

    testWidgets('copies a Swahili summary and snackbar in Swahili', (tester) async {
      await tester.pumpWidget(
        _host(MoveInCostCalculatorCard(property: _property()), locale: const Locale('sw')),
      );

      await tester.tap(find.byIcon(Icons.copy_rounded));
      await tester.pump();

      expect(find.text('Muhtasari wa gharama umenakiliwa! Tayari kushiriki.'), findsOneWidget);
      expect(copied, contains('Mchanganuo wa Gharama za Kuhamia'));
      expect(copied, contains('Amana ya usalama (mwezi 1, mara moja)'));
      expect(copied, contains('Imekokotolewa kupitia programu ya Roost'));
      expect(copied, isNot(contains('Move-in Cost Breakdown')));
    });
  });
}
