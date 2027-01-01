import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/config.dart';
import 'package:roost_app/models/place.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';
import 'package:roost_app/services/place_search_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    AuthService.getTokenOverride = () async => 'test-token';
  });

  tearDown(() {
    ApiService.client = http.Client();
    AuthService.getTokenOverride = null;
  });

  test(
    'asks the places endpoint with the text, encoded, and the token',
    () async {
      final requests = <http.Request>[];
      ApiService.client = MockClient((r) async {
        requests.add(r);
        return http.Response('[]', 200);
      });

      await PlaceSearchService.search('Kilimani, Nairobi');

      final sent = requests.single;
      expect(sent.method, 'GET');
      expect(
        sent.url.toString().startsWith(
          '${AppConfig.baseUrl}/api/places/search?',
        ),
        isTrue,
      );
      expect(sent.url.queryParameters, {'q': 'Kilimani, Nairobi'});
      expect(sent.headers['Authorization'], 'Bearer test-token');
    },
  );

  test('adds the country only when one is given', () async {
    final requests = <http.Request>[];
    ApiService.client = MockClient((r) async {
      requests.add(r);
      return http.Response('[]', 200);
    });

    await PlaceSearchService.search('Westlands', countryCode: 'KE');
    await PlaceSearchService.search('Westlands');

    expect(requests[0].url.queryParameters, {
      'q': 'Westlands',
      'country': 'KE',
    });
    expect(requests[1].url.queryParameters, {'q': 'Westlands'});
  });

  test('returns the places in the order the server sent them', () async {
    ApiService.client = MockClient(
      (_) async => http.Response(
        jsonEncode([
          {
            'name': 'London, Greater London, England, United Kingdom',
            'latitude': 51.5072,
            'longitude': -0.1276,
          },
          {
            'name': 'London, Ontario, Canada',
            'latitude': 42.9849,
            'longitude': -81.2453,
          },
        ]),
        200,
      ),
    );

    final places = await PlaceSearchService.search('London');

    expect(places, const [
      Place(
        name: 'London, Greater London, England, United Kingdom',
        latitude: 51.5072,
        longitude: -0.1276,
      ),
      Place(
        name: 'London, Ontario, Canada',
        latitude: 42.9849,
        longitude: -81.2453,
      ),
    ]);
  });

  test('an empty answer is an empty list', () async {
    ApiService.client = MockClient((_) async => http.Response('[]', 200));

    expect(await PlaceSearchService.search('Nowhereville'), isEmpty);
  });

  test(
    "throws the server's reason, with its status, when the lookup is busy",
    () async {
      ApiService.client = MockClient(
        (_) async => http.Response(
          '{"error": "Place search is busy. Please try again in a moment."}',
          503,
        ),
      );

      await expectLater(
        PlaceSearchService.search('London'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 503)
              .having(
                (e) => e.message,
                'message',
                'Place search is busy. Please try again in a moment.',
              ),
        ),
      );
    },
  );

  test(
    'a result missing a field is a contract error, not a default place',
    () async {
      ApiService.client = MockClient(
        (_) async => http.Response(
          jsonEncode([
            {'name': 'London', 'latitude': 51.5},
          ]),
          200,
        ),
      );

      await expectLater(
        PlaceSearchService.search('London'),
        throwsA(isA<TypeError>()),
      );
    },
  );
}
