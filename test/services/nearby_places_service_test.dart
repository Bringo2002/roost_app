import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/services/api_error_reporting.dart';
import 'package:roost_app/services/crash_reporter.dart';
import 'package:roost_app/services/nearby_places_service.dart';
import '../helpers/fake_crash_reporter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const lat = -1.286389;
  const lng = 36.817223;

  /// Every category [NearbyPlacesService] looks up.
  const allCategories = {
    'supermarket',
    'pharmacy',
    'mall',
    'hospital',
    'school',
    'bus_station',
    'bank',
    'restaurant',
    'police',
    'gas_station',
  };

  Set<String> allExcept(String category) => allCategories.difference({category});

  /// A Google result [degreesNorth] of latitude north of the listing
  /// (0.001 degrees is about 111 m).
  Map<String, Object?> place(String name, double degreesNorth) => {
        'name': name,
        'geometry': {
          'location': {'lat': lat + degreesNorth, 'lng': lng},
        },
      };

  http.Response answer(List<Object?> results) => http.Response(
        jsonEncode({'status': 'OK', 'results': results}),
        200,
        headers: {'content-type': 'application/json'},
      );

  http.Response status(String code) => http.Response(
        jsonEncode({'status': code, 'results': []}),
        200,
        headers: {'content-type': 'application/json'},
      );

  late FakeCrashReporter fake;

  setUp(() {
    fake = FakeCrashReporter();
    CrashReporting.instance = fake;
    NearbyPlacesService.clearCache();
  });

  tearDown(() {
    CrashReporting.instance = const NoopCrashReporter();
    NearbyPlacesService.apiKeyOverride = null;
    NearbyPlacesService.client = http.Client();
    NearbyPlacesService.clearCache();
    ApiErrorReporting.reset();
  });

  test('returns no facilities when no Places key is configured', () async {
    final result = await NearbyPlacesService.fetch(
      latitude: lat,
      longitude: lng,
    );
    expect(result, isEmpty);
  });

  group('with a Places key', () {
    setUp(() => NearbyPlacesService.apiKeyOverride = 'test-key');

    void googleAnswers(FutureOr<http.Response> Function(http.Request) handler) {
      NearbyPlacesService.client = MockClient((request) async => handler(request));
    }

    test('keeps the nearest place, not the first one Google lists', () async {
      googleAnswers((_) => answer([
            place('Far Mart', 0.009), // about 1 km
            place('Near Mart', 0.001), // about 110 m
          ]));

      final result = await NearbyPlacesService.fetch(
        latitude: lat,
        longitude: lng,
        excludeCategories: allExcept('supermarket'),
      );

      expect(result.single.name, 'Near Mart');
      expect(result.single.category, 'supermarket');
      expect(result.single.distanceMeters, closeTo(111, 5));
    });

    test('asks Google for the nearest first, with no radius', () async {
      late Map<String, String> sent;
      googleAnswers((request) {
        sent = request.url.queryParameters;
        return status('ZERO_RESULTS');
      });

      await NearbyPlacesService.fetch(
        latitude: lat,
        longitude: lng,
        excludeCategories: allExcept('bank'),
      );

      expect(sent['rankby'], 'distance');
      expect(sent['type'], 'bank');
      expect(sent.containsKey('radius'), isFalse);
    });

    test('ignores places beyond 2 km and places with no position', () async {
      googleAnswers((_) => answer([
            place('Too Far', 0.03), // about 3.3 km
            {'name': 'No Position'},
            {
              'name': 'Bad Position',
              'geometry': {
                'location': {'lat': 'north', 'lng': lng},
              },
            },
          ]));

      final result = await NearbyPlacesService.fetch(
        latitude: lat,
        longitude: lng,
        excludeCategories: allExcept('police'),
      );

      expect(result, isEmpty);
    });

    test('asks for every category at once, not one after another', () async {
      final everyoneAsked = Completer<void>();
      var asked = 0;
      googleAnswers((_) async {
        if (++asked == allCategories.length) everyoneAsked.complete();
        // Held until all ten requests are in flight: asking one at a time
        // would never get there and would time out.
        await everyoneAsked.future;
        return answer([place('Somewhere', 0.001)]);
      });

      final result = await NearbyPlacesService.fetch(latitude: lat, longitude: lng);

      expect(result.map((f) => f.category).toSet(), allCategories);
    });

    test('a request that failed is asked again next time', () async {
      googleAnswers((_) => http.Response('', 500));
      final first = await NearbyPlacesService.fetch(
        latitude: lat,
        longitude: lng,
        excludeCategories: allExcept('mall'),
      );
      expect(first, isEmpty);

      googleAnswers((_) => answer([place('Mall One', 0.002)]));
      final second = await NearbyPlacesService.fetch(
        latitude: lat,
        longitude: lng,
        excludeCategories: allExcept('mall'),
      );

      expect(second.single.name, 'Mall One');
    });

    test('a category with nothing in range is remembered, not asked again',
        () async {
      var calls = 0;
      googleAnswers((_) {
        calls++;
        return status('ZERO_RESULTS');
      });

      for (var i = 0; i < 2; i++) {
        await NearbyPlacesService.fetch(
          latitude: lat,
          longitude: lng,
          excludeCategories: allExcept('school'),
        );
      }

      expect(calls, 1);
    });

    test('a call with every category excluded asks nothing and reports nothing',
        () async {
      NearbyPlacesService.apiKeyOverride = '';
      var called = false;
      googleAnswers((_) {
        called = true;
        return status('ZERO_RESULTS');
      });

      final result = await NearbyPlacesService.fetch(
        latitude: lat,
        longitude: lng,
        excludeCategories: allCategories,
      );

      expect(result, isEmpty);
      expect(called, isFalse);
      expect(fake.errors, isEmpty);
    });

    group('fillMissing', () {
      const serverMall = NearbyFacility(
        name: 'Server Mall',
        category: 'mall',
        distanceMeters: 900,
        latitude: lat + 0.008,
        longitude: lng,
      );
      const serverSchool = NearbyFacility(
        name: 'Server School',
        category: 'school',
        distanceMeters: 300,
        latitude: lat + 0.003,
        longitude: lng,
      );

      test('does not ask for categories the server already supplied', () async {
        final asked = <String>[];
        googleAnswers((request) {
          asked.add(request.url.queryParameters['type']!);
          return status('ZERO_RESULTS');
        });

        await NearbyPlacesService.fillMissing(
          latitude: lat,
          longitude: lng,
          known: const [serverMall, serverSchool],
        );

        expect(asked, hasLength(allCategories.length - 2));
        expect(asked, isNot(contains('shopping_mall')));
        expect(asked, isNot(contains('school')));
        expect(asked, containsAll(['bank', 'restaurant', 'police']));
      });

      test('keeps the server entries and adds the rest, nearest first',
          () async {
        googleAnswers((request) {
          return switch (request.url.queryParameters['type']) {
            'bank' => answer([place('Test Bank', 0.001)]), // about 110 m
            'police' => answer([place('Test Police', 0.015)]), // about 1.7 km
            _ => status('ZERO_RESULTS'),
          };
        });

        final result = await NearbyPlacesService.fillMissing(
          latitude: lat,
          longitude: lng,
          known: const [serverMall, serverSchool],
        );

        expect(result.map((f) => f.name),
            ['Test Bank', 'Server School', 'Server Mall', 'Test Police']);
        expect(result, contains(same(serverMall)));
        expect(result, contains(same(serverSchool)));
      });

      test('returns the same list when Google adds nothing', () async {
        googleAnswers((_) => status('ZERO_RESULTS'));
        const known = [serverMall];

        final result = await NearbyPlacesService.fillMissing(
          latitude: lat,
          longitude: lng,
          known: known,
        );

        expect(result, same(known));
      });

      test('fills every category when the server supplied none', () async {
        googleAnswers((_) => answer([place('Somewhere', 0.001)]));

        final result = await NearbyPlacesService.fillMissing(
          latitude: lat,
          longitude: lng,
          known: const [],
        );

        expect(result.map((f) => f.category).toSet(), allCategories);
      });
    });
  });
}
