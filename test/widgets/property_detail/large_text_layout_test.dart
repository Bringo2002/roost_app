import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:roost_app/controllers/property_detail_controller.dart';
import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/services/rent_estimator_service.dart';
import 'package:roost_app/theme/app_text_styles.dart';
import 'package:roost_app/theme/app_theme.dart';
import 'package:roost_app/widgets/property/property_card.dart';
import 'package:roost_app/widgets/property_detail/dual_contact_card.dart';
import 'package:roost_app/widgets/property_detail/fair_price_indicator.dart';
import 'package:roost_app/widgets/property_detail/free_viewings_banner.dart';
import 'package:roost_app/widgets/property_detail/listing_caution_card.dart';
import 'package:roost_app/widgets/property_detail/market_price_index_card.dart';
import 'package:roost_app/widgets/property_detail/move_in_cost_calculator_card.dart';
import 'package:roost_app/widgets/property_detail/nearby_facilities_section.dart';
import 'package:roost_app/widgets/property_detail/nearby_facility_row.dart';
import 'package:roost_app/widgets/property_detail/property_bottom_bar.dart';
import 'package:roost_app/widgets/property_detail/quick_stats_row.dart';
import 'package:roost_app/widgets/property_detail/trust_verification_card.dart';

import '../../helpers/load_roboto.dart';

/// Phones are routinely set to a large system font. These tests render every
/// section of the listing detail page, and the listing card that leads to it,
/// at increasing text scales on a small phone screen and fail on a layout
/// overflow (Flutter's yellow-and-black stripes). The bottom bar, which is
/// pinned rather than scrolled, is also checked to keep both actions on screen.
///
/// Android lets people scale text to 2x in Display settings and iOS reaches
/// about 3x with the accessibility sizes, so those are the two scales checked
/// beyond the default.

/// A small, common Android phone: 360 x 640 logical pixels.
const _screen = Size(360, 640);

const _scales = <double>[1.0, 2.0, 3.0];

/// Long, realistic values: a descriptive Nairobi listing title, a long
/// neighbourhood, and two-part names. Short fixtures hide overflow.
const _longTitle = 'Spacious Modern 2 Bedroom Apartment With Rooftop Terrace';
const _longLocation = 'Kileleshwa, Lavington Green Estate, Nairobi';

Property _property() {
  return Property(
    id: 1,
    title: _longTitle,
    description: 'A lovely place to call home.',
    location: _longLocation,
    price: 125000,
    bedrooms: 3,
    type: 'RENTAL',
    landlordPhone: '+254712345678',
    available: true,
    verified: true,
    gpsVerified: true,
    documentVerified: true,
    documentCount: 3,
    riskFlags: const [],
    imageUrls: const [],
    bathrooms: 2,
    houseType: 'Maisonette',
    managerRole: 'CARETAKER',
    landlordName: 'Wanjiru Kamau-Otieno',
    caretakerName: 'Christopher Mwangangi',
    caretakerPhone: '+254700111222',
    waterFee: 800,
    garbageFee: 300,
    serviceCharge: 2500,
    depositMonths: 2,
    priceComparisonAverage: 98000,
    priceComparisonSampleSize: 14,
    priceComparisonPercentDiff: 27,
  );
}

RentEstimate _estimate() => const RentEstimate(
      minPrice: 80000,
      medianPrice: 98000,
      maxPrice: 140000,
      rating: MarketRating.fairPrice,
      percentile: 0.62,
      valueDrivers: [
        ValueDriver(label: 'Rooftop terrace and parking', impact: '+5-10%', isPositive: true),
        ValueDriver(label: 'Missing water storage tank', impact: '-5-8%', isPositive: false),
      ],
      comparableCount: 14,
    );

/// A named section of the page and the widget that builds it.
class _Section {
  const _Section(this.name, this.build);

  final String name;
  final Widget Function() build;
}

final _sections = <_Section>[
  _Section('PropertyCard', () => PropertyCard(property: _property())),
  _Section('QuickStatsRow', () => QuickStatsRow(property: _property())),
  _Section('TrustVerificationCard', () => TrustVerificationCard(property: _property())),
  _Section('FairPriceIndicator', () => FairPriceIndicator(property: _property())),
  _Section(
    'MarketPriceIndexCard',
    () => MarketPriceIndexCard(property: _property(), estimator: (_) async => _estimate()),
  ),
  _Section('MoveInCostCalculatorCard', () => MoveInCostCalculatorCard(property: _property())),
  _Section('DualContactCard', () => DualContactCard(property: _property())),
  _Section(
    'ListingCautionCard',
    () => const ListingCautionCard(
      riskFlags: ['REPORTED', 'COMMUNITY_INACCURATE', 'PRICE_BELOW_MARKET'],
    ),
  ),
  _Section(
    'FreeViewingsBanner',
    () => FreeViewingsBanner(controller: PropertyDetailController(property: _property())),
  ),
  _Section(
    'NearbyFacilityRow',
    () => const NearbyFacilityRow(
      facility: NearbyFacility(
        name: 'Yaya Centre Shopping Mall',
        category: 'mall',
        distanceMeters: 1234,
        latitude: -1.29,
        longitude: 36.79,
      ),
    ),
  ),
  _Section(
    'NearbyFacilitiesSection with a Show all button',
    () => NearbyFacilitiesSection(
      facilities: [
        for (var i = 0; i < 7; i++)
          NearbyFacility(
            name: 'Place number $i with a fairly long name',
            category: 'school',
            distanceMeters: 150.0 * (i + 1),
            latitude: -1.29,
            longitude: 36.79,
          ),
      ],
    ),
  ),
  _Section(
    'NearbyFacilitiesSection',
    () => const NearbyFacilitiesSection(
      facilities: [
        NearbyFacility(
          name: 'Yaya Centre Shopping Mall',
          category: 'mall',
          distanceMeters: 154,
          latitude: -1.29,
          longitude: 36.79,
        ),
        NearbyFacility(
          name: 'The Very Long Named Regional Referral and Teaching Hospital',
          category: 'hospital',
          distanceMeters: 1734,
          latitude: -1.3,
          longitude: 36.8,
        ),
      ],
    ),
  ),
];

/// Pumps [child] on the small phone at [scale] and lets entrance animations
/// and stubbed async loads finish. `pumpAndSettle` is avoided on purpose: some
/// sections animate indefinitely, and a fixed settle time keeps the run bounded.
Future<void> _pumpAt(WidgetTester tester, Widget child, double scale, {bool scrollable = true}) async {
  tester.view
    ..physicalSize = _screen
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.darkTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: app!,
      ),
      home: Scaffold(
        body: scrollable ? SingleChildScrollView(child: child) : child,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 2));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Measure text with the fonts the app really draws with. Without them the
  // test font draws every character as a wide square, so rows that fit on a
  // real phone overflow here. Most text is plain Roboto (Android's default,
  // read from the Flutter SDK); AppTextStyles uses Inter, which is bundled
  // (see pubspec.yaml), so nothing is fetched. Both are loaded before the
  // first frame.
  setUpAll(() async {
    await loadRobotoFromSdk();
    GoogleFonts.config.allowRuntimeFetching = false;
    for (final weight in const [
      FontWeight.w400,
      FontWeight.w500,
      FontWeight.w600,
      FontWeight.w700,
      FontWeight.w800,
      FontWeight.w900,
    ]) {
      GoogleFonts.inter(fontWeight: weight);
    }
    await GoogleFonts.pendingFonts();
  });

  // Taps fire haptics; give the platform channel a no-op handler.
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

  group('test harness', () {
    // Guards the fonts: with the square test font every character has the
    // same width, so "iiii" and "MMMM" measure the same and every layout
    // check below would be judging the wrong widths.
    testWidgets('measures text with proportional fonts', (tester) async {
      double widthOf(String text, TextStyle? style) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: TextDirection.ltr,
        )..layout();
        return painter.width;
      }

      await _pumpAt(tester, const SizedBox(), 1.0);
      final context = tester.element(find.byType(SizedBox));
      final plain = DefaultTextStyle.of(context).style;

      expect(widthOf('iiiiiiiiii', plain), lessThan(widthOf('MMMMMMMMMM', plain)));
      expect(widthOf('iiiiiiiiii', AppTextStyles.body), lessThan(widthOf('MMMMMMMMMM', AppTextStyles.body)));
    });

    // Guards the guard: if a scaled layout overflow stopped being reported,
    // every test below would pass for the wrong reason.
    testWidgets('reports an overflow that large text causes', (tester) async {
      await _pumpAt(
        tester,
        const Row(children: [Text('A label that only just fits at the default size')]),
        3.0,
        scrollable: false,
      );

      expect(tester.takeException(), isA<FlutterError>());
    });

    testWidgets('does not report one when the text wraps', (tester) async {
      await _pumpAt(
        tester,
        const Row(children: [Expanded(child: Text('A label that wraps instead of overflowing'))]),
        3.0,
        scrollable: false,
      );

      expect(tester.takeException(), isNull);
    });
  });

  for (final scale in _scales) {
    group('at ${scale}x text', () {
      for (final section in _sections) {
        testWidgets('${section.name} lays out without overflow', (tester) async {
          await _pumpAt(tester, section.build(), scale);

          // Any RenderFlex overflow or layout error surfaces here.
          expect(tester.takeException(), isNull);
        });
      }

      for (final withApply in [false, true]) {
        testWidgets(
          'PropertyBottomBar${withApply ? ' with Apply' : ''} keeps its actions on screen and tappable',
          (tester) async {
            var calls = 0;
            var chats = 0;
            var applies = 0;
            tester.view
              ..physicalSize = _screen
              ..devicePixelRatio = 1.0;
            addTearDown(tester.view.reset);

            await tester.pumpWidget(
              MaterialApp(
                theme: AppTheme.darkTheme,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                builder: (context, app) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
                  child: app!,
                ),
                home: Scaffold(
                  bottomNavigationBar: PropertyBottomBar(
                    property: _property(),
                    onCall: () => calls++,
                    onChat: () => chats++,
                    onApply: withApply ? () => applies++ : null,
                  ),
                ),
              ),
            );
            await tester.pump(const Duration(seconds: 1));

            expect(tester.takeException(), isNull);

            // The call button is an icon either way; the primary action is
            // the Chat label, or the Apply label when applying is possible.
            final call = find.byIcon(Icons.phone_outlined);
            final primary = find.text(withApply ? 'Apply' : 'Chat with host');
            final screen = Offset.zero & _screen;
            for (final target in [call, primary]) {
              final rect = tester.getRect(target);
              expect(screen.contains(rect.topLeft), isTrue, reason: '$target starts off screen');
              expect(
                screen.contains(rect.bottomRight - const Offset(0.5, 0.5)),
                isTrue,
                reason: '$target runs off screen',
              );
            }

            await tester.tap(call);
            await tester.tap(primary);
            expect(calls, 1);
            expect(withApply ? applies : chats, 1);
          },
        );
      }
    });
  }
}
