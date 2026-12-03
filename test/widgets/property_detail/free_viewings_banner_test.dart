import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roost_app/controllers/property_detail_controller.dart';
import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/widgets/property_detail/free_viewings_banner.dart';

Property _property() {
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
  );
}

Widget _host() {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: FreeViewingsBanner(controller: PropertyDetailController(property: _property())),
    ),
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

  group('FreeViewingsBanner report button', () {
    testWidgets('has a touch target of at least 44x44', (tester) async {
      await tester.pumpWidget(_host());

      final size = tester.getSize(find.byType(OutlinedButton));
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
    });

    testWidgets('is a button that says what it reports', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_host());

      expect(
        tester.getSemantics(find.bySemanticsLabel('Report a viewing fee')),
        isSemantics(label: 'Report a viewing fee', isButton: true, hasTapAction: true),
      );
      handle.dispose();
    });

    testWidgets('a tap just outside the visible pill still opens the report sheet', (tester) async {
      await tester.pumpWidget(_host());

      final pill = tester.getRect(find.text('Report'));
      // Well above the text, inside the 44px target but outside the pill.
      await tester.tapAt(Offset(pill.center.dx, pill.top - 12));
      await tester.pumpAndSettle();

      expect(find.text('Report Viewing Fee'), findsOneWidget);
    });

    testWidgets('activating it through semantics opens the report sheet', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_host());

      tester.semantics.tap(find.semantics.byLabel('Report a viewing fee'));
      await tester.pumpAndSettle();

      expect(find.text('Report Viewing Fee'), findsOneWidget);
      handle.dispose();
    });
  });
}
