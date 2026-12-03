import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/models/user.dart';
import 'package:roost_app/widgets/property_detail/trust_verification_card.dart';

Property _property({
  User? owner,
  bool verified = true,
  bool gpsVerified = false,
  bool documentVerified = false,
  int documentCount = 0,
  String? landlordName,
  String managerRole = 'LANDLORD',
  bool endorsed = false,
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
    verified: verified,
    gpsVerified: gpsVerified,
    documentVerified: documentVerified,
    documentCount: documentCount,
    riskFlags: const [],
    imageUrls: const [],
    bathrooms: 1,
    managerRole: managerRole,
    landlordEndorsed: endorsed,
    landlordName: landlordName,
    owner: owner,
  );
}

Widget _wrap(Widget child, {Locale locale = const Locale('en')}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

void main() {
  group('TrustVerificationCard host avatar', () {
    testWidgets(
      'caps only one cache dimension so a non-square photo keeps its aspect ratio',
      (tester) async {
        final owner = User(
          id: 1,
          name: 'Brian H',
          email: 'brian@example.com',
          role: 'LANDLORD',
          avatarUrl: 'https://example.com/avatar.jpg',
        );

        await tester.pumpWidget(
          _wrap(TrustVerificationCard(property: _property(owner: owner))),
        );

        final image = tester.widget<CachedNetworkImage>(
          find.byType(CachedNetworkImage),
        );
        expect(image.memCacheWidth, isNotNull);
        expect(
          image.memCacheHeight,
          isNull,
          reason: 'Setting both memCacheWidth and memCacheHeight decodes the '
              'photo to an exact square and distorts it.',
        );
      },
    );

    testWidgets('shows the letter fallback and no network image without a photo', (
      tester,
    ) async {
      final owner = User(
        id: 1,
        name: 'Brian H',
        email: 'brian@example.com',
        role: 'LANDLORD',
      );

      await tester.pumpWidget(
        _wrap(TrustVerificationCard(property: _property(owner: owner))),
      );

      expect(find.byType(CachedNetworkImage), findsNothing);
      expect(find.text('B'), findsOneWidget);
    });
  });

  group('TrustVerificationCard checkpoint semantics', () {
    testWidgets('a fully verified listing reads every checkpoint as verified', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_wrap(TrustVerificationCard(property: _property())));

      for (final label in const [
        'Phone SMS, Verified',
        'GPS Location, Verified',
        'Doc Proof, Verified',
      ]) {
        expect(
          tester.getSemantics(find.bySemanticsLabel(label)),
          isSemantics(label: label, isButton: true, hasTapAction: true),
        );
      }
      handle.dispose();
    });

    testWidgets('an unverified listing reads GPS and document proof as pending', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _wrap(TrustVerificationCard(property: _property(verified: false))),
      );

      // Phone is always shown as verified; the other two follow the listing.
      expect(find.bySemanticsLabel('Phone SMS, Verified'), findsOneWidget);
      expect(find.bySemanticsLabel('GPS Location, Pending'), findsOneWidget);
      expect(find.bySemanticsLabel('Doc Proof, Pending'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('each checkpoint follows its own flag', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _wrap(
          TrustVerificationCard(
            property: _property(verified: false, gpsVerified: true),
          ),
        ),
      );

      expect(find.bySemanticsLabel('GPS Location, Verified'), findsOneWidget);
      expect(find.bySemanticsLabel('Doc Proof, Pending'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('submitted documents read as verified, as the public payload only carries a count', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _wrap(
          TrustVerificationCard(
            property: _property(verified: false, documentCount: 2),
          ),
        ),
      );

      expect(find.bySemanticsLabel('Doc Proof, Verified'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('the checkpoint names and state words are localized to Swahili', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _wrap(
          TrustVerificationCard(property: _property(verified: false)),
          locale: const Locale('sw'),
        ),
      );

      expect(find.bySemanticsLabel('SMS ya Simu, Imethibitishwa'), findsOneWidget);
      expect(find.bySemanticsLabel('Mahali (GPS), Inasubiri'), findsOneWidget);
      expect(find.bySemanticsLabel('Hati, Inasubiri'), findsOneWidget);
      expect(find.bySemanticsLabel('Phone SMS, Imethibitishwa'), findsNothing);
      handle.dispose();
    });

    testWidgets('a checkpoint opens the details sheet, whose rows spell out the state', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _wrap(TrustVerificationCard(property: _property(verified: false))),
      );

      tester.semantics.tap(find.semantics.byLabel('GPS Location, Pending'));
      await tester.pumpAndSettle();

      expect(find.text('Roost Trust & Verification Proof'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp(r'^On-Site GPS Location, Pending\.')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^Phone Authenticated, Verified\.')),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('TrustVerificationCard host line', () {
    final owner = User(id: 1, name: 'Brian H', email: 'b@example.com', role: 'LANDLORD', responseTime: '15 min');

    testWidgets('wraps a bare duration in a localized sentence', (tester) async {
      await tester.pumpWidget(_wrap(TrustVerificationCard(property: _property(owner: owner))));
      expect(find.text('Usually responds within 15 min'), findsOneWidget);
    });

    testWidgets('does not double a duration the backend already phrased', (tester) async {
      final phrased = User(
        id: 1,
        name: 'Brian H',
        email: 'b@example.com',
        role: 'LANDLORD',
        responseTime: 'Usually responds within 15 min',
      );
      await tester.pumpWidget(_wrap(TrustVerificationCard(property: _property(owner: phrased))));
      expect(find.text('Usually responds within 15 min'), findsOneWidget);
      expect(find.textContaining('within Usually'), findsNothing);
    });

    testWidgets('says the response time is unavailable when there is none', (tester) async {
      await tester.pumpWidget(_wrap(TrustVerificationCard(property: _property(owner: User(id: 1, name: 'Brian H', email: 'b@example.com', role: 'LANDLORD')))));
      expect(find.text('Response time unavailable'), findsOneWidget);
    });

    testWidgets('the response sentence is Swahili, with the backend duration kept as sent', (tester) async {
      await tester.pumpWidget(
        _wrap(TrustVerificationCard(property: _property(owner: owner)), locale: const Locale('sw')),
      );
      expect(find.text('Kwa kawaida hujibu ndani ya 15 min'), findsOneWidget);
      expect(find.text('Usually responds within 15 min'), findsNothing);
    });

    testWidgets('falls back to a localized host name when the listing has none', (tester) async {
      await tester.pumpWidget(_wrap(TrustVerificationCard(property: _property())));
      expect(find.text('Landlord'), findsOneWidget);

      await tester.pumpWidget(
        _wrap(TrustVerificationCard(property: _property()), locale: const Locale('sw')),
      );
      expect(find.text('Mwenye nyumba'), findsOneWidget);
      expect(find.text('Landlord'), findsNothing);
    });

    testWidgets('the role badge follows the listing and the locale', (tester) async {
      await tester.pumpWidget(
        _wrap(TrustVerificationCard(property: _property(managerRole: 'CARETAKER', endorsed: true))),
      );
      expect(find.text('Landlord Endorsed Caretaker'), findsOneWidget);

      await tester.pumpWidget(
        _wrap(
          TrustVerificationCard(property: _property(managerRole: 'CARETAKER', endorsed: true)),
          locale: const Locale('sw'),
        ),
      );
      expect(find.text('Landlord Endorsed Caretaker'), findsNothing);
      expect(find.text('Msimamizi Aliyeidhinishwa na Mwenye Nyumba'), findsOneWidget);
    });
  });

  group('TrustVerificationCard visible text', () {
    testWidgets('shows the heading and the three checkpoint names', (tester) async {
      await tester.pumpWidget(_wrap(TrustVerificationCard(property: _property())));

      expect(find.text('Landlord Verification Proof'), findsOneWidget);
      expect(find.text('Phone SMS'), findsOneWidget);
      expect(find.text('GPS Location'), findsOneWidget);
      expect(find.text('Doc Proof'), findsOneWidget);
    });

    testWidgets('the verified banner shows only for a verified listing', (tester) async {
      const banner = '100% Verified Listing & Landlord — identity, location & document proofs confirmed.';

      await tester.pumpWidget(_wrap(TrustVerificationCard(property: _property())));
      expect(find.text(banner), findsOneWidget);

      await tester.pumpWidget(_wrap(TrustVerificationCard(property: _property(verified: false))));
      expect(find.text(banner), findsNothing);
    });

    testWidgets('heading, checkpoints and banner are Swahili', (tester) async {
      await tester.pumpWidget(
        _wrap(TrustVerificationCard(property: _property()), locale: const Locale('sw')),
      );

      expect(find.text('Uthibitisho wa Mwenye Nyumba'), findsOneWidget);
      expect(find.text('SMS ya Simu'), findsOneWidget);
      expect(find.text('Mahali (GPS)'), findsOneWidget);
      expect(find.text('Hati'), findsOneWidget);
      expect(find.textContaining('100% Verified'), findsNothing);
      expect(find.textContaining('Wamethibitishwa 100%'), findsOneWidget);
    });
  });

  group('TrustVerificationCard details sheet', () {
    testWidgets('shows the English explanation and closes with Got It', (tester) async {
      await tester.pumpWidget(_wrap(TrustVerificationCard(property: _property(verified: false))));

      await tester.tap(find.text('GPS Location'));
      await tester.pumpAndSettle();

      expect(find.text('Roost Trust & Verification Proof'), findsOneWidget);
      expect(
        find.text('Roost protects tenants by verifying landlord identity, location, and property authorization.'),
        findsOneWidget,
      );
      expect(find.text('Phone Authenticated'), findsOneWidget);
      expect(find.text('Landlord phone number verified via SMS OTP.'), findsOneWidget);
      expect(find.text('On-Site GPS Location'), findsOneWidget);
      expect(find.text('Landlord captured live coordinates physically at the property.'), findsOneWidget);
      expect(find.text('Ownership / Utility Proof'), findsOneWidget);
      expect(find.text('Title deed, utility bill or ID photo uploaded for review.'), findsOneWidget);

      await tester.tap(find.text('Got It'));
      await tester.pumpAndSettle();
      expect(find.text('Roost Trust & Verification Proof'), findsNothing);
    });

    testWidgets('is fully Swahili, rows included', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _wrap(TrustVerificationCard(property: _property(verified: false)), locale: const Locale('sw')),
      );

      await tester.tap(find.text('Mahali (GPS)'));
      await tester.pumpAndSettle();

      expect(find.text('Uthibitisho wa Uaminifu wa Roost'), findsOneWidget);
      expect(find.text('Simu Imethibitishwa'), findsOneWidget);
      expect(find.text('Mahali Halisi (GPS)'), findsOneWidget);
      expect(find.text('Uthibitisho wa Umiliki / Huduma'), findsOneWidget);
      expect(find.text('Nimeelewa'), findsOneWidget);
      expect(find.text('Got It'), findsNothing);
      expect(find.text('Roost Trust & Verification Proof'), findsNothing);
      expect(
        find.bySemanticsLabel(RegExp(r'^Mahali Halisi \(GPS\), Inasubiri\.')),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('TrustVerificationCard checkpoint touch targets', () {
    testWidgets('each checkpoint pill is at least 44px tall', (tester) async {
      await tester.pumpWidget(_wrap(TrustVerificationCard(property: _property())));

      for (final title in const ['Phone SMS', 'GPS Location', 'Doc Proof']) {
        final pill = find.ancestor(of: find.text(title), matching: find.byType(InkWell)).first;
        expect(tester.getSize(pill).height, greaterThanOrEqualTo(44), reason: title);
      }
    });
  });
}

