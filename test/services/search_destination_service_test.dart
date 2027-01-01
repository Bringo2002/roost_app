import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/models/place.dart';
import 'package:roost_app/services/search_destination_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const london = Place(
    name: 'London, Greater London, England, United Kingdom',
    latitude: 51.5072,
    longitude: -0.1276,
  );
  const nairobi = Place(
    name: 'Nairobi, Kenya',
    latitude: -1.2921,
    longitude: 36.8219,
  );

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('nothing is chosen until the user chooses', () async {
    expect(await SearchDestinationService.load(), isNull);
  });

  test('a saved destination is there again on the next load', () async {
    await SearchDestinationService.save(london);

    expect(await SearchDestinationService.load(), london);
    expect(await SearchDestinationService.load(), london);
  });

  test('choosing another place replaces the first', () async {
    await SearchDestinationService.save(london);
    await SearchDestinationService.save(nairobi);

    expect(await SearchDestinationService.load(), nairobi);
  });

  test('clearing goes back to no destination', () async {
    await SearchDestinationService.save(london);

    await SearchDestinationService.clear();

    expect(await SearchDestinationService.load(), isNull);
  });

  test('clearing when nothing is saved is harmless', () async {
    await SearchDestinationService.clear();

    expect(await SearchDestinationService.load(), isNull);
  });

  test(
    'a saved value that cannot be read is dropped, not kept forever',
    () async {
      for (final bad in [
        'not json',
        '[]',
        '{"name": "London"}',
        '{"name": "London", "latitude": "x", "longitude": 1}',
      ]) {
        SharedPreferences.setMockInitialValues({'search_destination': bad});

        expect(await SearchDestinationService.load(), isNull, reason: bad);

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.containsKey('search_destination'), isFalse, reason: bad);
      }
    },
  );
}
