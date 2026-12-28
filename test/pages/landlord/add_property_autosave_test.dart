import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/pages/landlord/add_property_page.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';

void main() {
  setUp(() {
    AuthService.getTokenOverride = () async => 'fake-token';
  });

  tearDown(() {
    AuthService.getTokenOverride = null;
    ApiService.client = http.Client();
  });

  testWidgets('tells the landlord when an autosave fails', (tester) async {
    ApiService.client = MockClient(
      (request) async => http.Response('{"message":"nope"}', 400),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: AddPropertyPage(
          editingProperty: Property(
            id: 1,
            title: 'Listing',
            description: '',
            location: 'Nairobi',
            price: 25000,
            bedrooms: 1,
            type: 'RENTAL',
            landlordPhone: '+254700000000',
            available: true,
            status: 'DRAFT',
          ),
          // The amenities step has nothing to validate before moving on.
          initialStep: 3,
        ),
      ),
    );
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(
      find.text('Could not save your progress. Tap Save Draft to try again.'),
      findsOneWidget,
    );
  });
}
