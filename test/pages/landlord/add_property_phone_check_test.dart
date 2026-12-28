import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/pages/landlord/add_property_page.dart';
import 'package:roost_app/pages/profile/phone_verification_page.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';

import '../../helpers/offline_images.dart';

const _connectionError =
    'Could not publish. Check your connection and try again.';

/// A listing that passes every wizard step, so the submit button reaches the
/// phone check.
Property _completeListing() => Property(
      id: 1,
      title: 'Listing',
      description: '',
      location: 'Nairobi',
      price: 25000,
      bedrooms: 1,
      type: 'RENTAL',
      landlordPhone: '+254700000000',
      available: true,
      latitude: -1.2921,
      longitude: 36.8219,
      imageUrls: const [
        'https://example.com/1.jpg',
        'https://example.com/2.jpg',
        'https://example.com/3.jpg',
      ],
    );

Future<void> _openReviewStep(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: AddPropertyPage(
        editingProperty: _completeListing(),
        // The review step, where the submit button lives.
        initialStep: 5,
      ),
    ),
  );
}

Future<void> _submit(WidgetTester tester) async {
  await _openReviewStep(tester);
  await tester.tap(find.text('Save Changes'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    useOfflineImages();
    AuthService.getTokenOverride = () async => 'fake-token';
  });

  tearDown(() {
    AuthService.getTokenOverride = null;
    ApiService.client = http.Client();
  });

  testWidgets(
      'stays in the wizard and saves nothing when the phone check fails',
      (tester) async {
    final requests = <String>[];
    ApiService.client = MockClient((request) async {
      requests.add('${request.method} ${request.url.path}');
      throw const SocketException('offline');
    });

    await _submit(tester);

    expect(find.text(_connectionError), findsOneWidget);
    expect(find.byType(PhoneVerificationPage), findsNothing);
    expect(requests, ['GET /api/users/me']);
  });

  testWidgets('asks an unverified landlord to verify their phone',
      (tester) async {
    ApiService.client = MockClient(
      (request) async => http.Response('{"phoneVerified":false}', 200),
    );

    await _submit(tester);

    expect(find.byType(PhoneVerificationPage), findsOneWidget);
    expect(find.text(_connectionError), findsNothing);
  });

  testWidgets('a second tap during the phone check does not publish again',
      (tester) async {
    final phoneCheck = Completer<http.Response>();
    final requests = <String>[];
    ApiService.client = MockClient((request) {
      requests.add('${request.method} ${request.url.path}');
      return phoneCheck.future;
    });
    await _openReviewStep(tester);
    final button = tester.getCenter(find.text('Save Changes'));

    await tester.tapAt(button);
    await tester.pump();
    await tester.tapAt(button);
    await tester.pump();

    expect(requests, ['GET /api/users/me']);
    phoneCheck.complete(http.Response('{"phoneVerified":false}', 200));
    await tester.pumpAndSettle();
    expect(find.byType(PhoneVerificationPage), findsOneWidget);
  });

  testWidgets('the button works again after a failed phone check',
      (tester) async {
    var checks = 0;
    ApiService.client = MockClient((request) async {
      checks++;
      throw const SocketException('offline');
    });
    await _submit(tester);
    // Let the message time out so it cannot cover the button.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    expect(checks, 2);
  });
}
