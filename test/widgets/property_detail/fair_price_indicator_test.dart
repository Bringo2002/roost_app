import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/models/country_config.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/services/country_service.dart';
import 'package:roost_app/widgets/property_detail/fair_price_indicator.dart';
import 'package:shared_preferences/shared_preferences.dart';

Property _property({double? average = 50000, int? sampleSize = 12, double? percentDiff = -20, String country = 'KE'}) {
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
    priceComparisonAverage: average,
    priceComparisonSampleSize: sampleSize,
    priceComparisonPercentDiff: percentDiff,
    country: country,
  );
}

Widget _wrap(Widget child, {Locale locale = const Locale('en')}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Tapping fires a haptic; give the platform channel a no-op handler.
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => null,
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  group('FairPriceIndicator label', () {
    testWidgets('says how far below similar listings the price is', (tester) async {
      await tester.pumpWidget(_wrap(FairPriceIndicator(property: _property(percentDiff: -20))));

      expect(find.text('20% below similar listings nearby'), findsOneWidget);
    });

    testWidgets('says how far above similar listings the price is', (tester) async {
      await tester.pumpWidget(_wrap(FairPriceIndicator(property: _property(percentDiff: 30))));

      expect(find.text('30% above similar listings nearby'), findsOneWidget);
    });

    testWidgets('says in line inside the neutral band', (tester) async {
      await tester.pumpWidget(_wrap(FairPriceIndicator(property: _property(percentDiff: 5))));

      expect(find.text('In line with similar listings nearby'), findsOneWidget);
    });

    testWidgets('renders nothing without comparison data', (tester) async {
      await tester.pumpWidget(_wrap(FairPriceIndicator(property: _property(percentDiff: null))));

      expect(find.textContaining('similar listings'), findsNothing);
      expect(find.text('Cheaper'), findsNothing);
    });
  });

  group('FairPriceIndicator accessibility', () {
    testWidgets('is one button announcing the same sentence a sighted user reads', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_wrap(FairPriceIndicator(property: _property(percentDiff: -20))));

      expect(
        tester.getSemantics(find.bySemanticsLabel('20% below similar listings nearby')),
        isSemantics(label: '20% below similar listings nearby', isButton: true, hasTapAction: true),
      );
      handle.dispose();
    });

    testWidgets('the gradient bar end labels are still drawn but not read out as separate stops', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_wrap(FairPriceIndicator(property: _property(percentDiff: -20))));

      expect(find.text('Cheaper'), findsOneWidget);
      expect(find.text('More expensive'), findsOneWidget);
      expect(find.bySemanticsLabel('Cheaper'), findsNothing);
      expect(find.bySemanticsLabel('More expensive'), findsNothing);
      handle.dispose();
    });

    testWidgets('activating it through semantics shows how the comparison was made', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_wrap(FairPriceIndicator(property: _property(percentDiff: -20))));

      tester.semantics.tap(find.semantics.byLabel('20% below similar listings nearby'));
      await tester.pump();

      expect(find.text('Based on 12 similar listings nearby. Average rent: KES 50,000.'), findsOneWidget);
      handle.dispose();
    });

    testWidgets("the average rent is shown in the listing's own currency", (tester) async {
      await tester.pumpWidget(_wrap(FairPriceIndicator(property: _property(percentDiff: -20, country: 'GB'))));

      await tester.tap(find.text('20% below similar listings nearby'));
      await tester.pump();

      expect(find.text('Based on 12 similar listings nearby. Average rent: £50,000.'), findsOneWidget);
    });

    testWidgets('a real tap shows it too', (tester) async {
      await tester.pumpWidget(_wrap(FairPriceIndicator(property: _property(percentDiff: -20))));

      await tester.tap(find.text('20% below similar listings nearby'));
      await tester.pump();

      expect(find.text('Based on 12 similar listings nearby. Average rent: KES 50,000.'), findsOneWidget);
    });
  });

  group('FairPriceIndicator localization', () {
    testWidgets('the label variants and bar ends are in Swahili', (tester) async {
      await tester.pumpWidget(
        _wrap(FairPriceIndicator(property: _property(percentDiff: -20)), locale: const Locale('sw')),
      );

      expect(find.text('Asilimia 20 chini ya mali zinazofanana zilizo karibu'), findsOneWidget);
      expect(find.text('Nafuu zaidi'), findsOneWidget);
      expect(find.text('Ghali zaidi'), findsOneWidget);
      expect(find.text('Cheaper'), findsNothing);
    });

    testWidgets('the above and in-line variants are in Swahili', (tester) async {
      await tester.pumpWidget(
        _wrap(FairPriceIndicator(property: _property(percentDiff: 30)), locale: const Locale('sw')),
      );
      expect(find.text('Asilimia 30 juu ya mali zinazofanana zilizo karibu'), findsOneWidget);

      await tester.pumpWidget(
        _wrap(FairPriceIndicator(property: _property(percentDiff: 5)), locale: const Locale('sw')),
      );
      expect(find.text('Sawa na mali zinazofanana zilizo karibu'), findsOneWidget);
    });

    testWidgets('the screen-reader label is the Swahili sentence', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _wrap(FairPriceIndicator(property: _property(percentDiff: -20)), locale: const Locale('sw')),
      );

      expect(
        tester.getSemantics(find.bySemanticsLabel('Asilimia 20 chini ya mali zinazofanana zilizo karibu')),
        isSemantics(
          label: 'Asilimia 20 chini ya mali zinazofanana zilizo karibu',
          isButton: true,
          hasTapAction: true,
        ),
      );
      handle.dispose();
    });

    testWidgets('the snackbar explains the basis in Swahili', (tester) async {
      await tester.pumpWidget(
        _wrap(FairPriceIndicator(property: _property(percentDiff: -20)), locale: const Locale('sw')),
      );

      await tester.tap(find.text('Asilimia 20 chini ya mali zinazofanana zilizo karibu'));
      await tester.pump();

      expect(
        find.text('Kulingana na mali 12 zinazofanana zilizo karibu. Kodi ya wastani: KES 50,000.'),
        findsOneWidget,
      );
    });

    testWidgets('the snackbar uses the singular for a single comparable listing', (tester) async {
      await tester.pumpWidget(
        _wrap(FairPriceIndicator(property: _property(percentDiff: -20, sampleSize: 1))),
      );

      await tester.tap(find.text('20% below similar listings nearby'));
      await tester.pump();

      expect(find.text('Based on 1 similar listing nearby. Average rent: KES 50,000.'), findsOneWidget);
    });

    testWidgets('the snackbar formats a larger average with thousands separators', (tester) async {
      await tester.pumpWidget(
        _wrap(FairPriceIndicator(property: _property(percentDiff: -20, average: 1250000))),
      );

      await tester.tap(find.text('20% below similar listings nearby'));
      await tester.pump();

      expect(find.text('Based on 12 similar listings nearby. Average rent: KES 1,250,000.'), findsOneWidget);
    });

    group("average rent follows the listing's country", () {
      // CountryService is a singleton and setCountry() also saves the choice to
      // SharedPreferences. Without a mock that call goes to a platform plugin
      // that a widget test does not have, and on some machines it never
      // returns, so the test hangs until the 10 minute timeout.
      setUp(() => SharedPreferences.setMockInitialValues({}));

      Future<void> useCountry(CountryConfig country) =>
          CountryService.instance.setCountry(country);

      // The viewer's own country is Kenya in every test below except the
      // Kenyan listing's, so a currency that comes out right can only have
      // come from the listing, not from where the person is browsing.
      Future<void> expectSnackbar(
        WidgetTester tester,
        String text, {
        required String country,
        double average = 50000,
      }) async {
        await tester.pumpWidget(
          _wrap(FairPriceIndicator(property: _property(percentDiff: -20, average: average, country: country))),
        );
        await tester.tap(find.text('20% below similar listings nearby'));
        await tester.pump();
        expect(find.text('Based on 12 similar listings nearby. Average rent: $text.'), findsOneWidget);
      }

      setUp(() => addTearDown(() => useCountry(CountryConfig.kenya)));

      testWidgets('a Kenyan listing shows KES, even to a viewer in India', (tester) async {
        await useCountry(CountryConfig.india);
        await expectSnackbar(tester, 'KES 50,000', country: 'KE');
      });

      testWidgets('a listing in the United States shows a dollar sign with no gap', (tester) async {
        await expectSnackbar(tester, r'$50,000', country: 'US');
      });

      testWidgets('a listing in India shows rupees with Indian digit grouping', (tester) async {
        await expectSnackbar(tester, '₹12,50,000', country: 'IN', average: 1250000);
      });

      testWidgets('a listing in the UAE shows AED', (tester) async {
        await expectSnackbar(tester, 'AED 50,000', country: 'AE');
      });

      testWidgets('it matches how the listing price itself is written', (tester) async {
        await expectSnackbar(tester, CountryService.priceFor('NG', 50000), country: 'NG');
        expect(CountryService.priceFor('NG', 50000), startsWith('₦'));
      });
    });
  });
}

