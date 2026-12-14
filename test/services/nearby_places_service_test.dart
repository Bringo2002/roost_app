import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/services/nearby_places_service.dart';

void main() {
  test('returns no facilities when no Places key is configured', () async {
    final result = await NearbyPlacesService.fetch(
      latitude: -1.286389,
      longitude: 36.817223,
    );
    expect(result, isEmpty);
  });
}
