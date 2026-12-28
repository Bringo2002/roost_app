import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/pages/landlord/add_property_page.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';

/// Opens the wizard on an existing listing with [status], over a page that can
/// show the confirmation after the wizard closes.
Future<void> _openListing(WidgetTester tester, String status) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => AddPropertyPage(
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
                    status: status,
                  ),
                  // The amenities step has nothing to validate or load.
                  initialStep: 3,
                ),
              ),
            ),
            child: const Text('Open wizard'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open wizard'));
  await tester.pumpAndSettle();
}

void _respond(String body, int status) {
  ApiService.client =
      MockClient((request) async => http.Response(body, status));
}

void main() {
  setUp(() {
    AuthService.getTokenOverride = () async => 'fake-token';
    _respond('{"id":1}', 200);
  });

  tearDown(() {
    AuthService.getTokenOverride = null;
    ApiService.client = http.Client();
  });

  const cases = {
    'DRAFT': ('Save Draft', 'Draft saved. Resume it anytime from your listings.'),
    'PUBLISHED': ('Save', 'Changes saved to your published listing.'),
    'RENTED': ('Save', 'Changes saved.'),
  };

  cases.forEach((status, wording) {
    final (label, message) = wording;

    testWidgets('saving a $status listing says "$message"', (tester) async {
      await _openListing(tester, status);

      await tester.tap(find.widgetWithText(TextButton, label));
      await tester.pumpAndSettle();

      expect(find.text(message), findsOneWidget);
    });
  });

  testWidgets('a failed save of a published listing does not mention a draft',
      (tester) async {
    _respond('{"message":"nope"}', 400);
    await _openListing(tester, 'PUBLISHED');

    await tester.tap(find.widgetWithText(TextButton, 'Save'));
    await tester.pumpAndSettle();

    expect(find.text('Could not save changes: nope'), findsOneWidget);
  });

  testWidgets('a failed autosave of a draft points to Save Draft',
      (tester) async {
    _respond('{"message":"nope"}', 400);
    await _openListing(tester, 'DRAFT');

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(
      find.text('Could not save your progress. Tap Save Draft to try again.'),
      findsOneWidget,
    );
  });
}
