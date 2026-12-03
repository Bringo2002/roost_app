import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/models/user.dart';
import 'package:roost_app/pages/search/apply_page.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';

/// An unsigned token whose payload carries [name], enough for the name prefill.
String _token(String name) {
  String part(Map<String, dynamic> json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  return '${part({'alg': 'none'})}.${part({'name': name})}.sig';
}

/// Opens the apply page from a button, so tests can see what it pops with.
Widget _host({Object? Function(Object?)? onResult}) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () async {
              final result = await Navigator.push<bool>(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      const ApplyPage(propertyId: 7, propertyTitle: 'Muthaiga Villa'),
                ),
              );
              onResult?.call(result);
            },
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
}

Future<void> _open(WidgetTester tester, {Object? Function(Object?)? onResult}) async {
  // Tall enough that the whole form is on screen without scrolling.
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_host(onResult: onResult));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Finder get _nameField => find.byType(TextFormField).at(0);
Finder get _nationalIdField => find.byType(TextFormField).at(1);
Finder get _incomeField => find.byType(TextFormField).at(2);
Finder get _submit => find.widgetWithText(ElevatedButton, 'Submit application');

void main() {
  _eligibilityTests();

  setUp(() {
    AuthService.getTokenOverride = () async => _token('Jane Doe');
  });

  tearDown(() {
    ApiService.client = http.Client();
    AuthService.getTokenOverride = null;
  });

  testWidgets('shows the listing title and prefills the name', (tester) async {
    await _open(tester);

    expect(find.text('Muthaiga Villa'), findsOneWidget);
    expect(find.text('Jane Doe'), findsOneWidget);
  });

  testWidgets('blocks submitting without a name and sends nothing', (tester) async {
    var calls = 0;
    ApiService.client = MockClient((r) async {
      calls++;
      return http.Response('{}', 200);
    });
    await _open(tester);

    await tester.enterText(_nameField, '   ');
    await tester.tap(_submit);
    await tester.pumpAndSettle();

    expect(find.text('Enter your full name'), findsOneWidget);
    expect(calls, 0);
  });

  testWidgets('rejects a name longer than the backend accepts', (tester) async {
    await _open(tester);

    await tester.enterText(_nameField, 'a' * 256);
    await tester.tap(_submit);
    await tester.pumpAndSettle();

    expect(find.text('Keep this under 255 characters'), findsOneWidget);
  });

  testWidgets('submits the details, then pops true', (tester) async {
    late Map<String, dynamic> body;
    ApiService.client = MockClient((r) async {
      expect(r.url.path, '/api/applications');
      body = jsonDecode(r.body) as Map<String, dynamic>;
      return http.Response('{}', 200);
    });
    Object? result;
    await _open(tester, onResult: (r) => result = r);

    await tester.enterText(_nameField, '  Jane Wanjiru  ');
    await tester.enterText(_nationalIdField, '12345678');
    await tester.tap(find.text('Self-employed'));
    await tester.enterText(_incomeField, '85,000');
    await tester.tap(_submit);
    await tester.pumpAndSettle();

    expect(body, {
      'propertyId': 7,
      'fullName': 'Jane Wanjiru',
      'nationalId': '12345678',
      'employmentStatus': 'Self-employed',
      'monthlyIncome': 85000.0,
    });
    expect(result, true);
    expect(find.byType(ApplyPage), findsNothing);
  });

  testWidgets('leaves blank optional fields out of the request', (tester) async {
    late Map<String, dynamic> body;
    ApiService.client = MockClient((r) async {
      body = jsonDecode(r.body) as Map<String, dynamic>;
      return http.Response('{}', 200);
    });
    await _open(tester);

    await tester.tap(_submit);
    await tester.pumpAndSettle();

    expect(body, {'propertyId': 7, 'fullName': 'Jane Doe'});
  });

  testWidgets('shows the server message and stays open on failure', (tester) async {
    ApiService.client = MockClient((r) async => http.Response(
        jsonEncode({'error': 'You have already applied for this property'}), 400));
    Object? result = 'untouched';
    await _open(tester, onResult: (r) => result = r);

    await tester.tap(_submit);
    await tester.pumpAndSettle();

    expect(find.text('You have already applied for this property'), findsOneWidget);
    expect(find.byType(ApplyPage), findsOneWidget);
    expect(result, 'untouched');
    // The form is usable again so the tenant can retry.
    expect(_submit, findsOneWidget);
  });
}

Property _listing({int? id = 7, bool available = true, User? owner}) => Property(
      id: id,
      title: 'Muthaiga Villa',
      description: 'A lovely place to call home.',
      location: 'Muthaiga, Nairobi',
      price: 90000,
      bedrooms: 3,
      type: 'RENTAL',
      landlordPhone: '+254712345678',
      available: available,
      owner: owner,
    );

User _hostUser(String email) =>
    User(id: 1, name: 'Host', email: email, role: 'LANDLORD');

void _eligibilityTests() {
  group('canApplyFor', () {
    test('is true for a signed-in tenant on an available listing', () {
      expect(canApplyFor(_listing(owner: _hostUser('host@x.com')), 'tenant@x.com'), isTrue);
    });

    test('is true when the listing has no owner details to compare', () {
      expect(canApplyFor(_listing(), 'tenant@x.com'), isTrue);
    });

    test('is false when nobody is signed in', () {
      expect(canApplyFor(_listing(), null), isFalse);
      expect(canApplyFor(_listing(), '  '), isFalse);
    });

    test('is false for the listing\'s own host, ignoring case', () {
      expect(canApplyFor(_listing(owner: _hostUser('Host@X.com')), ' host@x.com '), isFalse);
    });

    test('is false for a taken listing', () {
      expect(canApplyFor(_listing(available: false), 'tenant@x.com'), isFalse);
    });

    test('is false for a listing without an id', () {
      expect(canApplyFor(_listing(id: null), 'tenant@x.com'), isFalse);
    });
  });
}
