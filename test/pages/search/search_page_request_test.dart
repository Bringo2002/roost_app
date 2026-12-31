import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/pages/search/search_page.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';
import 'package:roost_app/services/location_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Exercises the real request path of the Search page: what it sends to
/// GET /api/properties/filter for the text in the box, and what it does with
/// the responses. HTTP is stubbed through ApiService.client, the same seam the
/// other page tests use.
void main() {
  late List<Uri> filterRequests;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    AuthService.getTokenOverride = () async => null;
    LocationService.getCurrentPositionOverride = () => Future<Position?>.value(Position(
          latitude: -1.2921,
          longitude: 36.8219,
          timestamp: DateTime(2026, 12, 19),
          accuracy: 5,
          altitude: 0,
          altitudeAccuracy: 0,
          heading: 0,
          headingAccuracy: 0,
          speed: 0,
          speedAccuracy: 0,
        ));
    filterRequests = [];
  });

  tearDown(() {
    ApiService.client = http.Client();
    AuthService.getTokenOverride = null;
    LocationService.getCurrentPositionOverride = null;
  });

  Map<String, dynamic> listing(int id, String title) => {
        'id': id,
        'title': title,
        'description': '',
        'location': 'Kilimani, Nairobi',
        'price': 25000,
        'bedrooms': 1,
        'bathrooms': 1,
        'houseType': 'BEDSITTER',
        'type': 'RENTAL',
        'available': true,
        'landlordPhone': '+254712345678',
      };

  /// Answers every /filter request with [respond], and records it.
  MockClient client(Future<List<Map<String, dynamic>>> Function(Uri) respond) {
    return MockClient((request) async {
      if (request.url.path.endsWith('/api/properties/filter')) {
        filterRequests.add(request.url);
        return http.Response(jsonEncode(await respond(request.url)), 200);
      }
      if (request.url.path.endsWith('/api/properties/saved')) {
        return http.Response('[]', 200);
      }
      return http.Response('Not found', 404);
    });
  }

  Widget host() => const MaterialApp(
        locale: Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SearchPage(),
      );

  /// Lets timers, futures and one-shot animations run without waiting for
  /// looping ones (skeleton shimmer) to settle, which they never do.
  Future<void> run(WidgetTester tester, [int ms = 400]) async {
    for (var i = 0; i < ms ~/ 50; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  final Finder box = find.byType(TextField).first;

  testWidgets('the first request has no q and carries the position', (tester) async {
    ApiService.client = client((_) async => [listing(1, 'Sunrise Court')]);
    await tester.pumpWidget(host());
    await run(tester);

    expect(filterRequests, hasLength(1));
    final q = filterRequests.single.queryParameters;
    expect(q.containsKey('q'), isFalse);
    expect(q['page'], '0');
    expect(q['lat'], '-1.2921');
    expect(q['lng'], '36.8219');
    expect(q.containsKey('sort'), isFalse);
  });

  testWidgets('typing sends the place text as q with lat and lng, from page 0', (tester) async {
    ApiService.client = client((_) async => [listing(1, 'Sunrise Court')]);
    await tester.pumpWidget(host());
    await run(tester);
    filterRequests.clear();

    await tester.enterText(box, 'Kilimani');
    await run(tester);

    expect(filterRequests, hasLength(1));
    final q = filterRequests.single.queryParameters;
    expect(q['q'], 'kilimani');
    expect(q['page'], '0');
    expect(q['lat'], '-1.2921');
    expect(q['lng'], '36.8219');
  });

  testWidgets('a typed city is sent with the device position, not instead of it', (tester) async {
    ApiService.client = client((_) async => []);
    await tester.pumpWidget(host());
    await run(tester);
    filterRequests.clear();

    await tester.enterText(box, 'Mombasa');
    await run(tester);

    final q = filterRequests.single.queryParameters;
    expect(q['q'], 'mombasa');
    expect(q['lat'], '-1.2921');
    expect(q['lng'], '36.8219');
  });

  testWidgets('price and house type typed in the box become typed parameters', (tester) async {
    ApiService.client = client((_) async => []);
    await tester.pumpWidget(host());
    await run(tester);
    filterRequests.clear();

    await tester.enterText(box, 'studio Kilimani under 20k');
    await run(tester);

    final q = filterRequests.single.queryParameters;
    expect(q['type'], 'STUDIO');
    expect(q['maxPrice'], '20000.0');
    expect(q['q'], 'kilimani');
  });

  testWidgets('the same text again does not send another request', (tester) async {
    ApiService.client = client((_) async => [listing(1, 'Sunrise Court')]);
    await tester.pumpWidget(host());
    await run(tester);

    await tester.enterText(box, 'Kilimani');
    await run(tester);
    final after = filterRequests.length;

    await tester.enterText(box, '  KILIMANI ');
    await run(tester);

    expect(filterRequests.length, after);
    // Let the 10s listing-event flush timer fire so none is pending at teardown.
    await tester.pump(const Duration(seconds: 11));
  });

  testWidgets('an empty page shows no error', (tester) async {
    ApiService.client = client((_) async => []);
    await tester.pumpWidget(host());
    await run(tester);

    await tester.enterText(box, 'Nowhereville');
    await run(tester);

    expect(find.textContaining('Something went wrong'), findsNothing);
    expect(find.textContaining('Try again'), findsNothing);
  });

  testWidgets('a slower, older response cannot overwrite a newer search', (tester) async {
    final first = Completer<List<Map<String, dynamic>>>();
    ApiService.client = client((url) async {
      switch (url.queryParameters['q']) {
        case 'westlands':
          return first.future; // answered last, after the newer search
        case 'kilimani':
          return [listing(2, 'Kilimani Heights')];
        default:
          return [];
      }
    });
    await tester.pumpWidget(host());
    await run(tester);

    await tester.enterText(box, 'Westlands');
    await run(tester);
    await tester.enterText(box, 'Kilimani');
    await run(tester);
    expect(find.text('Kilimani Heights'), findsOneWidget);

    first.complete([listing(1, 'Westlands Towers')]);
    await run(tester);

    expect(find.text('Kilimani Heights'), findsOneWidget);
    expect(find.text('Westlands Towers'), findsNothing);
  });

  /// Like [client], and also answers parse-intent with [intent].
  MockClient aiClient(
    List<Map<String, dynamic>> listings,
    Map<String, dynamic> intent,
    List<Uri> aiRequests,
  ) {
    final properties = client((_) async => listings);
    return MockClient((request) async {
      if (request.url.path.endsWith('/api/search/parse-intent')) {
        aiRequests.add(request.url);
        return http.Response(jsonEncode(intent), 200);
      }
      return http.Response.fromStream(
          await properties.send(http.Request(request.method, request.url)));
    });
  }

  Future<void> submit(WidgetTester tester, String text) async {
    await tester.enterText(box, text);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await run(tester);
  }

  testWidgets('submitting a place that has listings does not ask the AI', (tester) async {
    final aiRequests = <Uri>[];
    ApiService.client =
        aiClient([listing(1, 'Sunrise Court')], {'available': true}, aiRequests);
    await tester.pumpWidget(host());
    await run(tester);

    await submit(tester, 'Kilimani');

    expect(aiRequests, isEmpty);
    expect(tester.widget<TextField>(box).controller!.text, 'Kilimani');
    await tester.pump(const Duration(seconds: 11));
  });

  testWidgets('submitting text with no matches asks the AI once', (tester) async {
    final aiRequests = <Uri>[];
    ApiService.client = aiClient(
        [], {'available': true, 'locationHint': 'kilimani'}, aiRequests);
    await tester.pumpWidget(host());
    await run(tester);

    await submit(tester, 'nyumba kilimani');

    expect(aiRequests, hasLength(1));
    expect(tester.widget<TextField>(box).controller!.text, 'kilimani');
  });

  testWidgets('an AI answer with nothing in it keeps the typed text', (tester) async {
    final aiRequests = <Uri>[];
    ApiService.client = aiClient([], {'available': true}, aiRequests);
    await tester.pumpWidget(host());
    await run(tester);

    await submit(tester, 'Nowhereville');

    expect(aiRequests, hasLength(1));
    expect(tester.widget<TextField>(box).controller!.text, 'Nowhereville');
  });

  testWidgets('an empty list shows a spinner, not the empty state, while searching', (tester) async {
    final pending = Completer<List<Map<String, dynamic>>>();
    ApiService.client = client((url) async =>
        url.queryParameters['q'] == 'kilimani' ? await pending.future : <Map<String, dynamic>>[]);
    await tester.pumpWidget(host());
    await run(tester);
    expect(find.text('No properties found'), findsOneWidget);

    await tester.enterText(box, 'Kilimani');
    await run(tester);

    expect(find.text('No properties found'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    pending.complete([]);
    await run(tester);
    expect(find.text('No properties found'), findsOneWidget);
  });

  testWidgets('says so when saving a favorite fails', (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    // The stub answers the save request with a 404.
    ApiService.client = client((_) async => [listing(1, 'Sunrise Court')]);
    await tester.pumpWidget(host());
    await run(tester);

    await tester.tap(find.byIcon(Icons.favorite_border));
    await run(tester);

    expect(find.text("Couldn't update your favorites. Please try again."), findsOneWidget);
    expect(find.byIcon(Icons.favorite_border), findsOneWidget);
  });

  testWidgets('scrolling during a new search does not page the old one', (tester) async {
    final pending = Completer<List<Map<String, dynamic>>>();
    final page = [for (var i = 1; i <= 20; i++) listing(i, 'Listing $i')];
    ApiService.client = client((url) async =>
        url.queryParameters['q'] == 'kilimani' && url.queryParameters['page'] == '0'
            ? await pending.future
            : page);
    await tester.pumpWidget(host());
    await run(tester);

    Future<void> scrollToEnd() async {
      final controller = tester
          .widgetList<ListView>(find.byType(ListView))
          .firstWhere((list) => list.controller != null)
          .controller!;
      controller.jumpTo(0);
      controller.jumpTo(controller.position.maxScrollExtent);
      await run(tester);
    }

    Iterable<Uri> nextPages() =>
        filterRequests.where((url) => url.queryParameters['page'] == '1');

    await tester.enterText(box, 'Kilimani');
    await run(tester);
    await scrollToEnd();
    expect(nextPages(), isEmpty);

    // Once the new search has answered, scrolling pages it as usual.
    pending.complete(page);
    await run(tester);
    await scrollToEnd();
    expect(nextPages().map((url) => url.queryParameters['q']), contains('kilimani'));
    await tester.pump(const Duration(seconds: 11));
  });
}
