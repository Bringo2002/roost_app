import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roost_app/models/listing_review.dart';
import 'package:roost_app/theme/app_colors.dart';
import 'package:roost_app/widgets/landlord/review_step.dart';

ListingReview _review({
  String phone = '+254712345678',
  bool gpsVerified = false,
}) {
  return ListingReview(
    photoCount: 4,
    minPhotos: 3,
    title: 'Cozy Bedsitter',
    houseTypeLabel: '1 Bed',
    price: 25000,
    priceLabel: 'KES 25,000/mo',
    bedrooms: 1,
    bathrooms: 1,
    location: 'Kilimani, Nairobi',
    locationConfirmed: true,
    gpsVerified: gpsVerified,
    amenities: const ['WiFi / Fiber', 'Parking'],
    phone: phone,
    managementSummary: 'Direct Owner',
  );
}

void main() {
  const previewKey = ValueKey('preview');
  final edited = <int>[];
  var previewTapped = false;

  Future<void> pumpStep(
    WidgetTester tester, {
    ListingReview? review,
  }) async {
    edited.clear();
    previewTapped = false;
    // The whole step is taller than the default 800x600 test window.
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ReviewStep(
              review: review ?? _review(),
              preview: GestureDetector(
                onTap: () => previewTapped = true,
                child: const SizedBox(key: previewKey, width: 100, height: 50),
              ),
              onEdit: edited.add,
            ),
          ),
        ),
      ),
    );
  }

  Color? iconColor(WidgetTester tester, IconData icon) {
    return tester.widget<Icon>(find.byIcon(icon)).color;
  }

  testWidgets('shows the preview but ignores taps on it', (tester) async {
    await pumpStep(tester);

    expect(find.byKey(previewKey), findsOneWidget);
    await tester.tap(find.byKey(previewKey), warnIfMissed: false);

    expect(previewTapped, isFalse);
  });

  testWidgets('shows a row for every review item', (tester) async {
    await pumpStep(tester);

    for (final item in _review().items) {
      expect(find.text(item.title), findsOneWidget);
      expect(find.text(item.value), findsOneWidget);
    }
    expect(find.text('Edit'), findsNWidgets(6));
  });

  testWidgets('shows the publishing disclaimer', (tester) async {
    await pumpStep(tester);

    expect(
      find.textContaining('By publishing you agree to our listing guidelines'),
      findsOneWidget,
    );
  });

  group('Edit links', () {
    testWidgets('jump to the step each row summarizes', (tester) async {
      await pumpStep(tester);

      for (var i = 0; i < 6; i++) {
        await tester.tap(find.text('Edit').at(i));
      }

      expect(edited, [0, 1, 2, 3, 4, 4]);
    });
  });

  group('needs-attention styling', () {
    testWidgets('draws an ok row icon in the neutral color', (tester) async {
      await pumpStep(tester);

      expect(iconColor(tester, Icons.phone_outlined), Colors.white60);
    });

    testWidgets('draws a row that needs attention in the error color', (
      tester,
    ) async {
      await pumpStep(tester, review: _review(phone: ''));

      expect(iconColor(tester, Icons.phone_outlined), AppColors.destructive);
      expect(find.text('(no phone)'), findsOneWidget);
    });
  });

  group('GPS badge', () {
    testWidgets('shows when the location is GPS verified', (tester) async {
      await pumpStep(tester, review: _review(gpsVerified: true));

      expect(find.text('GPS verified'), findsOneWidget);
      expect(find.byIcon(Icons.verified_rounded), findsOneWidget);
      expect(
        iconColor(tester, Icons.verified_rounded),
        AppColors.landlordAccent,
      );
    });

    testWidgets('is hidden otherwise', (tester) async {
      await pumpStep(tester);

      expect(find.text('GPS verified'), findsNothing);
      expect(find.byIcon(Icons.verified_rounded), findsNothing);
    });
  });
}
