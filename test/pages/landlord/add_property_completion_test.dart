import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/pages/landlord/add_property_page.dart';
import 'package:roost_app/pages/search/property_detail_page.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';

import '../../helpers/offline_images.dart';

/// Keeps the navigator's route stack, so a test can see which page is on top
/// without building it. PropertyDetailPage needs services this suite does not
/// stand up.
class _RouteStack extends NavigatorObserver {
  final List<Route<dynamic>> routes = [];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      routes.add(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      routes.remove(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      routes[routes.indexOf(oldRoute!)] = newRoute!;
}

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

void main() {
  late _RouteStack stack;
  bool? wizardResult;

  setUp(() {
    useOfflineImages();
    stack = _RouteStack();
    wizardResult = null;
    AuthService.getTokenOverride = () async => 'fake-token';
    ApiService.client = MockClient((request) async {
      if (request.url.path.endsWith('/api/users/me')) {
        return http.Response('{"phoneVerified":true}', 200);
      }
      return http.Response('{"id":1}', 200);
    });
  });

  tearDown(() {
    AuthService.getTokenOverride = null;
    ApiService.client = http.Client();
  });

  /// Opens the wizard over a home page, saves the listing, and scrolls the
  /// success popup to [action].
  Future<void> saveAndFind(WidgetTester tester, String action) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        navigatorObservers: [stack],
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              wizardResult = await Navigator.push<bool>(
                context,
                MaterialPageRoute(
                  builder: (_) => AddPropertyPage(
                    editingProperty: _completeListing(),
                    initialStep: 5,
                  ),
                ),
              );
            },
            child: const Text('Open wizard'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open wizard'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(action));
    await tester.pumpAndSettle();
  }

  testWidgets('preview replaces the wizard and reports the listing as saved',
      (tester) async {
    await saveAndFind(tester, 'Preview Live Listing');

    await tester.tap(find.text('Preview Live Listing'));
    // Runs the pending navigation without painting a frame, so the preview
    // page is never built.
    await tester.idle();

    expect(stack.routes, hasLength(2));
    final top = stack.routes.last as MaterialPageRoute<dynamic>;
    expect(
      top.builder(tester.element(find.byType(Navigator))),
      isA<PropertyDetailPage>(),
    );
    expect(wizardResult, isTrue);
  });

  testWidgets('returning to the properties list closes the wizard',
      (tester) async {
    await saveAndFind(tester, 'Return to My Properties');

    await tester.tap(find.text('Return to My Properties'));
    await tester.pumpAndSettle();

    expect(find.byType(AddPropertyPage), findsNothing);
    expect(stack.routes, hasLength(1));
    expect(wizardResult, isTrue);
  });
}
