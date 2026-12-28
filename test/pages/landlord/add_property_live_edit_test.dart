import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/pages/landlord/add_property_page.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';

/// Opens the wizard on a published listing at [step], over a home page.
Future<void> _openPublished(WidgetTester tester, {required int step}) async {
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
                  ),
                  initialStep: step,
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

const _basicsStep = 1;
const _amenitiesStep = 3;

Future<void> _editTitle(WidgetTester tester) async {
  await tester.enterText(
      find.widgetWithText(TextField, 'Listing'), 'New title');
}

void main() {
  late List<String> requests;

  setUp(() {
    requests = [];
    AuthService.getTokenOverride = () async => 'fake-token';
    ApiService.client = MockClient((request) async {
      requests.add('${request.method} ${request.url.path}');
      return http.Response('{"id":1}', 200);
    });
  });

  tearDown(() {
    AuthService.getTokenOverride = null;
    ApiService.client = http.Client();
  });

  testWidgets('moving between steps does not save a published listing',
      (tester) async {
    await _openPublished(tester, step: _amenitiesStep);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(requests, isEmpty);
  });

  testWidgets('back closes at once when nothing was edited', (tester) async {
    await _openPublished(tester, step: _basicsStep);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.byType(AddPropertyPage), findsNothing);
    expect(find.text('Discard changes?'), findsNothing);
  });

  testWidgets('back asks before losing edits, and can keep them',
      (tester) async {
    await _openPublished(tester, step: _basicsStep);
    await _editTitle(tester);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();

    expect(find.byType(AddPropertyPage), findsOneWidget);
    expect(find.text('New title'), findsOneWidget);
  });

  testWidgets('discarding closes the wizard without saving', (tester) async {
    await _openPublished(tester, step: _basicsStep);
    await _editTitle(tester);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();

    expect(find.byType(AddPropertyPage), findsNothing);
    expect(requests, isEmpty);
  });
}
