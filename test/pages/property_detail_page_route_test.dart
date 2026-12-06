import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roost_app/models/property.dart';
import 'package:roost_app/pages/search/property_detail_page.dart';

Property _property() => Property(
      title: 'Test listing',
      description: 'Test',
      location: 'Nairobi',
      price: 20000,
      bedrooms: 1,
      type: 'RENTAL',
      landlordPhone: '+254712345678',
      available: true,
    );

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  group('PropertyDetailPage.route', () {
    test('on Android it is the fade route, not a sliding page route', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;

      final route = PropertyDetailPage.route<void>(_property());

      expect(route, isA<PageRouteBuilder<void>>());
      expect(route, isNot(isA<MaterialPageRoute<void>>()));
    });

    test('on iOS it stays the platform route so swipe-back keeps working', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

      final route = PropertyDetailPage.route<void>(_property());

      expect(route, isA<MaterialPageRoute<void>>());
    });
  });
}
