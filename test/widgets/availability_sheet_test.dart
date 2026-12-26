import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';
import 'package:roost_app/widgets/availability_sheet.dart';

void main() {
  late List<String> requests;
  late int status;

  setUp(() {
    requests = [];
    status = 200;
    AuthService.getTokenOverride = () async => null;
    ApiService.client = MockClient((request) async {
      requests.add('${request.method} ${request.url.path} ${request.body}');
      return http.Response('{"error":"Not your listing"}', status);
    });
  });

  tearDown(() {
    ApiService.client = http.Client();
    AuthService.getTokenOverride = null;
  });

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAvailabilitySheet(context, propertyId: 7),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('Still available confirms and closes', (tester) async {
    await open(tester);
    await tester.tap(find.text('Still available'));
    await tester.pumpAndSettle();

    expect(requests.single, contains('/api/properties/7/confirm'));
    expect(find.text('Mark as rented'), findsNothing);
  });

  testWidgets('Mark as rented hides the listing', (tester) async {
    await open(tester);
    await tester.tap(find.text('Mark as rented'));
    await tester.pumpAndSettle();

    expect(requests.single, startsWith('PATCH '));
    expect(requests.single, contains('"available":false'));
  });

  testWidgets('a refusal stays on screen for another try', (tester) async {
    status = 403;
    await open(tester);
    await tester.tap(find.text('Still available'));
    await tester.pumpAndSettle();

    expect(find.text('Still available'), findsOneWidget);
    expect(find.text('Mark as rented'), findsOneWidget);
  });
}
