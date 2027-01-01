import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/models/place.dart';

void main() {
  const london = Place(
    name: 'London, Greater London, England, United Kingdom',
    latitude: 51.5072,
    longitude: -0.1276,
  );

  group('Place.fromJson', () {
    test('reads the fields the backend sends', () {
      final place = Place.fromJson({
        'name': 'London, Greater London, England, United Kingdom',
        'latitude': 51.5072,
        'longitude': -0.1276,
      });

      expect(place, london);
    });

    test('accepts whole-number coordinates, which JSON may send as ints', () {
      final place = Place.fromJson({
        'name': 'Null Island',
        'latitude': 0,
        'longitude': 0,
      });

      expect(place.latitude, 0.0);
      expect(place.longitude, 0.0);
    });

    test('throws on a missing field instead of inventing a default', () {
      expect(
        () => Place.fromJson({'name': 'London', 'latitude': 51.5}),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => Place.fromJson({'latitude': 51.5, 'longitude': -0.12}),
        throwsA(isA<TypeError>()),
      );
    });

    test('throws on a field of the wrong type', () {
      expect(
        () => Place.fromJson({
          'name': 'London',
          'latitude': '51.5',
          'longitude': -0.12,
        }),
        throwsA(isA<TypeError>()),
      );
    });
  });

  test('toJson round-trips through fromJson', () {
    expect(Place.fromJson(london.toJson()), london);
  });

  test('equal places are equal and share a hash code', () {
    const same = Place(
      name: 'London, Greater London, England, United Kingdom',
      latitude: 51.5072,
      longitude: -0.1276,
    );

    expect(same, london);
    expect(same.hashCode, london.hashCode);
    expect(
      const Place(name: 'London', latitude: 51.5072, longitude: -0.1276),
      isNot(london),
    );
  });

  group('shortName', () {
    test('is the part before the first comma', () {
      expect(london.shortName, 'London');
      expect(
        const Place(
          name: 'Kilimani, Nairobi, Kenya',
          latitude: 0,
          longitude: 0,
        ).shortName,
        'Kilimani',
      );
    });

    test('is the whole name when it has no comma', () {
      expect(
        const Place(name: 'Dubai', latitude: 25.2, longitude: 55.3).shortName,
        'Dubai',
      );
    });
  });
}
