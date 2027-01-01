import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/models/place.dart';
import 'package:roost_app/utils/search_area.dart';

void main() {
  const london = Place(
    name: 'London, Greater London, England, United Kingdom',
    latitude: 51.5072,
    longitude: -0.1276,
  );

  group('resolveSearchArea', () {
    test('uses the current location when no destination is chosen', () {
      final area = resolveSearchArea(
        gpsLatitude: -1.2921,
        gpsLongitude: 36.8219,
      );

      expect(area!.latitude, -1.2921);
      expect(area.longitude, 36.8219);
      expect(area.isDestination, isFalse);
    });

    test('uses the destination when one is chosen', () {
      final area = resolveSearchArea(destination: london);

      expect(area!.latitude, 51.5072);
      expect(area.longitude, -0.1276);
      expect(area.isDestination, isTrue);
    });

    test('the destination wins over a GPS fix, however near or far', () {
      final area = resolveSearchArea(
        destination: london,
        gpsLatitude: -1.2921,
        gpsLongitude: 36.8219,
      );

      expect(area!.latitude, 51.5072);
      expect(area.longitude, -0.1276);
      expect(area.isDestination, isTrue);
    });

    test('is null with no destination and no location', () {
      expect(resolveSearchArea(), isNull);
    });

    test('half a GPS fix is no position', () {
      expect(resolveSearchArea(gpsLatitude: -1.2921), isNull);
      expect(resolveSearchArea(gpsLongitude: 36.8219), isNull);
    });
  });
}
