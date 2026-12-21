import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:geolocator/geolocator.dart';
import 'package:roost_app/pages/landlord/add_property_page.dart';
import 'package:roost_app/pages/landlord/endorsement_page.dart';
import 'package:roost_app/pages/landlord/landlord_dashboard_page.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';
import 'package:roost_app/services/location_service.dart';

/// One slim v2 my-listings item, matching PropertyListItemDto's shape
/// (see roost_app/lib/models/property.dart's fromJson -- fields this
/// omits fall back to their documented defaults).
Map<String, dynamic> _item({
  required int id,
  String title = 'Listing',
  String status = 'PUBLISHED',
  bool available = true,
}) {
  return {
    'id': id,
    'title': title,
    'location': 'Nairobi',
    'price': 25000,
    'bedrooms': 1,
    'type': 'RENTAL',
    'available': available,
    'imageUrl': null,
    'verified': false,
    'gpsVerified': false,
    'status': status,
    'listedAt': null,
    'landlordEndorsed': false,
    'endorsementToken': null,
    'ownerVerifyName': null,
    'ownerVerifyPhone': null,
    'managerRole': 'LANDLORD',
  };
}

/// One page of the MyListingsPageResponse envelope.
Map<String, dynamic> _page({
  required List<Map<String, dynamic>> items,
  int page = 0,
  bool hasNext = false,
  int total = 0,
  int drafts = 0,
  int available = 0,
  int rented = 0,
  int verified = 0,
}) {
  return {
    'items': items,
    'page': page,
    'size': 20,
    'hasNext': hasNext,
    'counts': {
      'total': total,
      'drafts': drafts,
      'available': available,
      'rented': rented,
      'verified': verified,
    },
  };
}

http.Response _json(Object body, [int statusCode = 200]) =>
    http.Response(jsonEncode(body), statusCode,
        headers: {'content-type': 'application/json'});

/// verify-gps returns the FULL PropertyResponseDto shape (via
/// PropertyResponseDto.forOwner), not the slim v2 list-item shape the
/// page's rows are normally populated from -- Property.fromJson handles
/// both uniformly, so adopting one of these into _myListings is safe.
Map<String, dynamic> _fullProperty(
    {required int id, bool verified = false, bool gpsVerified = true}) {
  return {
    'id': id,
    'title': 'Listing',
    'location': 'Nairobi',
    'price': 25000,
    'bedrooms': 1,
    'type': 'RENTAL',
    'landlordPhone': '+254700000000',
    'available': true,
    'status': 'PUBLISHED',
    'verified': verified,
    'gpsVerified': gpsVerified,
    'imageUrls': <String>[],
  };
}

/// A plausible, internally-consistent device fix -- see the same note in
/// landlord_verification_hub_page_test.dart on why this couldn't be
/// checked against the real `geolocator` package source here.
Position _fakePosition() => Position(
      latitude: -1.286389,
      longitude: 36.817223,
      timestamp: DateTime(2026),
      accuracy: 5,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );

void main() {
  setUp(() {
    // ApiService._getHeaders() always calls AuthService.getToken() first;
    // without this it would hit FlutterSecureStorage's real platform
    // channel and throw MissingPluginException before any mocked HTTP
    // call is ever reached.
    AuthService.getTokenOverride = () async => 'fake-token';
  });

  tearDown(() {
    // Don't let one test's stub leak into the next.
    AuthService.getTokenOverride = null;
    LocationService.getCurrentPositionOverride = null;
    ApiService.client = http.Client();
  });

  Widget wrap(Widget child) => MaterialApp(home: child);

  testWidgets('loads the first page and renders a listing', (tester) async {
    ApiService.client = MockClient((request) async {
      expect(request.url.path, '/api/v2/properties/my-listings');
      expect(request.url.queryParameters['page'], '0');
      expect(request.url.queryParameters['filter'], 'ALL');
      return _json(_page(
          items: [_item(id: 1, title: 'Cozy Bedsitter')],
          total: 1,
          available: 1));
    });

    await tester.pumpWidget(wrap(const LandlordDashboardPage()));
    await tester.pumpAndSettle();

    expect(find.text('Cozy Bedsitter'), findsOneWidget);
  });

  testWidgets('shows the retry error state when the first page fails',
      (tester) async {
    ApiService.client = MockClient((request) async => http.Response('', 500));

    await tester.pumpWidget(wrap(const LandlordDashboardPage()));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't load your listings"), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Retry'), findsOneWidget);
  });

  testWidgets('missing counts surfaces the retry error state', (tester) async {
    // No `counts` object is a contract break. The strict model must surface
    // it as a failed load, not render a dashboard of silent zeros.
    ApiService.client = MockClient((request) async {
      return _json({
        'items': [_item(id: 1, title: 'Should Not Render')],
        'page': 0,
        'size': 20,
        'hasNext': false,
      });
    });

    await tester.pumpWidget(wrap(const LandlordDashboardPage()));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't load your listings"), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Retry'), findsOneWidget);
    // Nothing from the half-valid response is applied.
    expect(find.text('Should Not Render'), findsNothing);
  });

  testWidgets('a malformed response shows a plain message and logs why',
      (tester) async {
    final logs = <String?>[];
    final original = debugPrint;
    // Restored in `finally`, not addTearDown: the framework checks that
    // debugPrint is back to normal before teardown callbacks run.
    debugPrint = (String? message, {int? wrapWidth}) => logs.add(message);
    try {
      ApiService.client = MockClient((request) async {
        return _json({
          'items': <Map<String, dynamic>>[],
          'page': 0,
          'size': 20,
          'hasNext': false,
        });
      });

      await tester.pumpWidget(wrap(const LandlordDashboardPage()));
      await tester.pumpAndSettle();

      expect(
          find.text('Something went wrong. Please try again.'), findsWidgets);
      expect(find.textContaining('response.counts'), findsNothing);
      expect(logs.any((l) => l!.contains('response.counts')), isTrue);
    } finally {
      debugPrint = original;
    }
  });

  testWidgets('an API error message is shown as the load failure reason',
      (tester) async {
    ApiService.client = MockClient((request) async {
      return _json({'error': 'Listings are unavailable'}, 503);
    });

    await tester.pumpWidget(wrap(const LandlordDashboardPage()));
    await tester.pumpAndSettle();

    expect(find.text('Listings are unavailable'), findsWidgets);
  });

  testWidgets('tapping Retry reloads after a failed first page',
      (tester) async {
    var callCount = 0;
    ApiService.client = MockClient((request) async {
      callCount++;
      if (callCount == 1) return http.Response('', 500);
      return _json(_page(
          items: [_item(id: 1, title: 'Recovered')], total: 1, available: 1));
    });

    await tester.pumpWidget(wrap(const LandlordDashboardPage()));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't load your listings"), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Recovered'), findsOneWidget);
    expect(callCount, 2);
  });

  testWidgets(
      'toggling an unavailable listing back on sends the PATCH body and flips the switch with no reload',
      (
    tester,
  ) async {
    var getCallCount = 0;
    Map<String, dynamic>? patchedBody;
    ApiService.client = MockClient((request) async {
      if (request.method == 'GET') {
        getCallCount++;
        return _json(_page(
            items: [_item(id: 1, available: false)], total: 1, rented: 1));
      }
      if (request.method == 'PATCH' &&
          request.url.path.endsWith('/availability')) {
        patchedBody = jsonDecode(request.body) as Map<String, dynamic>;
        return _json({});
      }
      fail('unexpected request: ${request.method} ${request.url}');
    });

    await tester.pumpWidget(wrap(const LandlordDashboardPage()));
    await tester.pumpAndSettle();

    // Starting from `available: false` skips the "Mark as Rented?"
    // confirmation dialog entirely (that only guards turning availability
    // OFF) -- this test is specifically about the optimistic-update path,
    // the dialog-gating behavior is covered separately below.
    final switchFinder = find.byType(Switch);
    expect(tester.widget<Switch>(switchFinder).value, isFalse);

    await tester.tap(switchFinder);
    await tester.pumpAndSettle();

    expect(patchedBody, {'available': true});
    expect(tester.widget<Switch>(switchFinder).value, isTrue);
    // Optimistic: the toggle must not trigger a full-list reload.
    expect(getCallCount, 1);
  });

  testWidgets(
      'turning availability off asks for confirmation; Cancel sends no request',
      (tester) async {
    ApiService.client = MockClient((request) async {
      if (request.method == 'GET') {
        return _json(_page(
            items: [_item(id: 1, available: true)], total: 1, available: 1));
      }
      fail('unexpected request: ${request.method} ${request.url}');
    });

    await tester.pumpWidget(wrap(const LandlordDashboardPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(find.text('Mark as Rented?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
  });

  testWidgets(
      'confirming "Mark as Rented" sends the PATCH; a failed toggle reverts and shows a snackbar',
      (
    tester,
  ) async {
    ApiService.client = MockClient((request) async {
      if (request.method == 'GET') {
        return _json(_page(
            items: [_item(id: 1, available: true)], total: 1, available: 1));
      }
      if (request.method == 'PATCH') return http.Response('server error', 500);
      fail('unexpected request: ${request.method} ${request.url}');
    });

    await tester.pumpWidget(wrap(const LandlordDashboardPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark as Rented'));
    await tester.pumpAndSettle();

    // Reverted back to available after the PATCH failed.
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    expect(find.text('Request failed with status: 500'), findsOneWidget);
  });

  testWidgets('deleting a listing confirms, sends DELETE, and removes the row',
      (tester) async {
    var deleteCalled = false;
    ApiService.client = MockClient((request) async {
      if (request.method == 'GET') {
        return _json(_page(
            items: [_item(id: 1, title: 'To Be Deleted')],
            total: 1,
            available: 1));
      }
      if (request.method == 'DELETE') {
        deleteCalled = true;
        return _json({});
      }
      fail('unexpected request: ${request.method} ${request.url}');
    });

    await tester.pumpWidget(wrap(const LandlordDashboardPage()));
    await tester.pumpAndSettle();
    expect(find.text('To Be Deleted'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Delete Listing'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(deleteCalled, isTrue);
    expect(find.text('To Be Deleted'), findsNothing);
  });

  testWidgets('a failed delete puts the row back and shows the reason',
      (tester) async {
    ApiService.client = MockClient((request) async {
      if (request.method == 'GET') {
        return _json(_page(
            items: [_item(id: 1, title: 'Keep Me')], total: 1, available: 1));
      }
      if (request.method == 'DELETE') {
        return _json({'error': 'Listing has active applications'}, 409);
      }
      fail('unexpected request: ${request.method} ${request.url}');
    });

    await tester.pumpWidget(wrap(const LandlordDashboardPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Keep Me'), findsOneWidget);
    expect(find.text('Listing has active applications'), findsOneWidget);
  });

  testWidgets('a failed prefetch explains why and does not open the form',
      (tester) async {
    ApiService.client = MockClient((request) async {
      if (request.url.path == '/api/v2/properties/my-listings') {
        return _json(_page(
            items: [_item(id: 1, title: 'Edit Me')], total: 1, available: 1));
      }
      // Not an object: parsing it throws a cast error, not an ApiException.
      if (request.url.path == '/api/properties/1') return _json([]);
      return _json({'error': 'unexpected request'}, 404);
    });

    await tester.pumpWidget(wrap(const LandlordDashboardPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();

    expect(
      find.text("Couldn't load full listing details: Something went wrong."),
      findsOneWidget,
    );
    expect(find.textContaining('subtype'), findsNothing);
    expect(find.byType(AddPropertyPage), findsNothing);
    expect(find.text('Edit Me'), findsOneWidget);
    final deleteButton = tester.widget<IconButton>(find.ancestor(
      of: find.byIcon(Icons.delete_outline_rounded),
      matching: find.byType(IconButton),
    ));
    expect(deleteButton.onPressed, isNotNull);
  });

  testWidgets('an API error while loading the listing keeps the form closed',
      (tester) async {
    ApiService.client = MockClient((request) async {
      if (request.url.path == '/api/v2/properties/my-listings') {
        return _json(_page(
            items: [_item(id: 1, title: 'Edit Me')], total: 1, available: 1));
      }
      return _json({'error': 'Listing not found'}, 404);
    });

    await tester.pumpWidget(wrap(const LandlordDashboardPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();

    expect(
      find.text("Couldn't load full listing details: Listing not found"),
      findsOneWidget,
    );
    expect(find.byType(AddPropertyPage), findsNothing);
  });

  testWidgets(
      'verifying GPS adopts the response, including a server-recomputed verified flag',
      (tester) async {
    LocationService.getCurrentPositionOverride = () async => _fakePosition();
    var getCallCount = 0;
    Map<String, dynamic>? postedBody;

    ApiService.client = MockClient((request) async {
      if (request.method == 'GET') {
        getCallCount++;
        return _json(
          _page(
              items: [_item(id: 1, status: 'PUBLISHED')],
              total: 1,
              available: 1,
              verified: 0),
        );
      }
      if (request.method == 'POST' &&
          request.url.path.endsWith('/verify-gps')) {
        postedBody = jsonDecode(request.body) as Map<String, dynamic>;
        // GPS was the last of three checks (phone + photos already
        // done) -- the server's response reflects BOTH flags flipping
        // in this one call, which is exactly what a local
        // gpsVerified-only flip would miss.
        return _json(_fullProperty(id: 1, verified: true, gpsVerified: true));
      }
      fail('unexpected request: ${request.method} ${request.url}');
    });

    await tester.pumpWidget(wrap(const LandlordDashboardPage()));
    await tester.pumpAndSettle();

    expect(find.text('0/1 Listings Fully Verified'), findsOneWidget);

    const pillText = 'Stand at property & tap to verify GPS location';
    await tester.ensureVisible(find.text(pillText));
    await tester.pumpAndSettle();
    await tester.tap(find.text(pillText));
    await tester.pumpAndSettle();

    expect(postedBody, {
      'latitude': -1.286389,
      'longitude': 36.817223,
      'accuracyMeters': 5,
      'capturedAtEpochMs': DateTime(2026).millisecondsSinceEpoch,
    });
    // The direct proof: _verifiedCount (server-synced, no bucket logic
    // of its own) must reflect the adopted response's `verified` flag,
    // not just the pill disappearing (which only proves gpsVerified).
    expect(find.text('1/1 Listings Fully Verified'), findsOneWidget);
    // The pill is only shown `if (isPublished && !property.gpsVerified)`
    // -- its disappearance is direct evidence the adopted response
    // applied, not just a local gpsVerified flip.
    expect(find.text(pillText), findsNothing);
    // The regression this guards: verifying GPS must not trigger a
    // full-list reload just to reflect one property's change.
    expect(getCallCount, 1);
  });

  testWidgets('a failed GPS verification shows a plain message',
      (tester) async {
    LocationService.getCurrentPositionOverride = () async => _fakePosition();
    ApiService.client = MockClient((request) async {
      if (request.method == 'GET') {
        return _json(_page(
            items: [_item(id: 1, status: 'PUBLISHED')],
            total: 1,
            available: 1));
      }
      // Not an object: adopting it throws a cast error, not an ApiException.
      if (request.method == 'POST') return _json([]);
      fail('unexpected request: ${request.method} ${request.url}');
    });

    await tester.pumpWidget(wrap(const LandlordDashboardPage()));
    await tester.pumpAndSettle();

    const pillText = 'Stand at property & tap to verify GPS location';
    await tester.ensureVisible(find.text(pillText));
    await tester.pumpAndSettle();
    await tester.tap(find.text(pillText));
    await tester.pumpAndSettle();

    expect(
      find.text("Couldn't verify this location. Please try again."),
      findsOneWidget,
    );
  });

  testWidgets('a verify-gps response missing a flag changes nothing',
      (tester) async {
    LocationService.getCurrentPositionOverride = () async => _fakePosition();
    ApiService.client = MockClient((request) async {
      if (request.method == 'GET') {
        return _json(_page(
            items: [_item(id: 1, status: 'PUBLISHED')],
            total: 1,
            available: 1));
      }
      // No `verified` flag: a contract break, not something to default.
      if (request.method == 'POST') return _json({'gpsVerified': true});
      fail('unexpected request: ${request.method} ${request.url}');
    });

    await tester.pumpWidget(wrap(const LandlordDashboardPage()));
    await tester.pumpAndSettle();

    const pillText = 'Stand at property & tap to verify GPS location';
    await tester.ensureVisible(find.text(pillText));
    await tester.pumpAndSettle();
    await tester.tap(find.text(pillText));
    await tester.pumpAndSettle();

    expect(
      find.text("Couldn't verify this location. Please try again."),
      findsOneWidget,
    );
    expect(find.text(pillText), findsOneWidget);
    expect(find.text('0/1 Listings Fully Verified'), findsOneWidget);
  });

  testWidgets('endorsing from the share fallback reloads the listings',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    var listingFetches = 0;
    final caretakerListing = {
      ..._item(id: 1),
      'managerRole': 'CARETAKER',
      'endorsementToken': 'tok-123',
    };
    ApiService.client = MockClient((request) async {
      if (request.url.path == '/api/v2/properties/my-listings') {
        listingFetches++;
        return _json(_page(items: [caretakerListing], total: 1, available: 1));
      }
      // GET loads the listing by its code; POST endorses it.
      return _json({
        ..._fullProperty(id: 1),
        'managerRole': 'CARETAKER',
        'landlordEndorsed': request.method == 'POST',
      });
    });
    final nameField = find.widgetWithText(TextField, 'Your full name');
    final phoneField = find.widgetWithText(TextField, 'Your phone number');

    await tester.pumpWidget(wrap(const LandlordDashboardPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send Link'));
    await tester.pumpAndSettle();
    await tester.enterText(nameField, 'Jane Owner');
    await tester.enterText(phoneField, '+254711000000');
    await tester.pump();
    await tester.tap(find.text('Approve & Endorse Listing'));
    await tester.pumpAndSettle();

    expect(listingFetches, 2);
  });

  testWidgets('View Badge loads the full listing and opens the page',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    var fullFetches = 0;
    final endorsedListing = {
      ..._item(id: 1),
      'managerRole': 'CARETAKER',
      'landlordEndorsed': true,
    };
    ApiService.client = MockClient((request) async {
      if (request.url.path == '/api/v2/properties/my-listings') {
        return _json(_page(items: [endorsedListing], total: 1, available: 1));
      }
      if (request.url.path == '/api/properties/1') {
        fullFetches++;
        return _json({
          ..._fullProperty(id: 1),
          'managerRole': 'CARETAKER',
          'landlordEndorsed': true,
        });
      }
      return _json({'error': 'unexpected request'}, 404);
    });

    await tester.pumpWidget(wrap(const LandlordDashboardPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View Badge'));
    await tester.pumpAndSettle();

    expect(fullFetches, 1);
    expect(find.byType(EndorsementPage), findsOneWidget);
    expect(find.text('Listing Fully Endorsed!'), findsOneWidget);
  });

  testWidgets('View Badge explains a failed load and does not open the page',
      (tester) async {
    final endorsedListing = {
      ..._item(id: 1),
      'managerRole': 'CARETAKER',
      'landlordEndorsed': true,
    };
    ApiService.client = MockClient((request) async {
      if (request.url.path == '/api/v2/properties/my-listings') {
        return _json(_page(items: [endorsedListing], total: 1, available: 1));
      }
      return _json({'error': 'Listing not found'}, 404);
    });

    await tester.pumpWidget(wrap(const LandlordDashboardPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View Badge'));
    await tester.pumpAndSettle();

    expect(
      find.text("Couldn't load full listing details: Listing not found"),
      findsOneWidget,
    );
    expect(find.byType(EndorsementPage), findsNothing);
  });
}
