import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/widgets/property_detail/listing_caution_card.dart';

Widget _host(List<String> flags) {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: SingleChildScrollView(child: ListingCautionCard(riskFlags: flags))),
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

  group('ListingCautionCard', () {
    testWidgets('renders nothing without a known flag', (tester) async {
      await tester.pumpWidget(_host(const ['SOMETHING_NEW']));

      expect(find.text('Worth double-checking'), findsNothing);
      expect(find.text('Learn more'), findsNothing);
    });

    testWidgets('shows a chip for each known flag and ignores unknown ones', (tester) async {
      await tester.pumpWidget(_host(const ['REPORTED', 'PRICE_BELOW_MARKET', 'SOMETHING_NEW']));

      expect(find.text('Recently reported'), findsOneWidget);
      expect(find.text('Price well below similar listings'), findsOneWidget);
      expect(find.text('Mixed visitor feedback'), findsNothing);
    });
  });

  group('ListingCautionCard learn-more button', () {
    testWidgets('has a touch target of at least 44px tall and spans the card', (tester) async {
      await tester.pumpWidget(_host(const ['REPORTED']));

      final size = tester.getSize(find.byType(TextButton));
      expect(size.height, greaterThanOrEqualTo(44));
      // The card pads its content by 16 and draws a 1px border on each side.
      expect(size.width, tester.getSize(find.byType(ListingCautionCard)).width - 2 * (16 + 1));
    });

    testWidgets('is a button whose name says what it opens', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(const ['REPORTED']));

      const label = 'Learn more about why this listing was flagged';
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        isSemantics(label: label, isButton: true, hasTapAction: true),
      );
      handle.dispose();
    });

    testWidgets('opens the details sheet with the detail text of every flag', (tester) async {
      await tester.pumpWidget(_host(const ['REPORTED', 'COMMUNITY_INACCURATE']));

      await tester.tap(find.text('Learn more'));
      await tester.pumpAndSettle();

      expect(find.textContaining('One or more renters have flagged an issue'), findsOneWidget);
      expect(find.textContaining("didn't fully match what was advertised"), findsOneWidget);
    });

    testWidgets('activating it through semantics opens the sheet too', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(const ['REPORTED']));

      tester.semantics.tap(find.semantics.byLabel('Learn more about why this listing was flagged'));
      await tester.pumpAndSettle();

      expect(find.textContaining('One or more renters have flagged an issue'), findsOneWidget);
      handle.dispose();
    });
  });
}
