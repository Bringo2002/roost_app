import 'package:roost_app/models/place.dart';

/// The position a search is about. It is the place the user chose to search
/// in, if they chose one, and otherwise wherever they are now.
///
/// These are different things. A renter in Nairobi planning a move to London
/// searches London while their phone is still in Kenya, and a GPS fix arriving
/// must never pull them back. Everything that needs "the search position" (the
/// request, the nearest-first order, the distance shown on each listing) reads
/// it from here, never from the GPS fix directly.
class SearchArea {
  const SearchArea({
    required this.latitude,
    required this.longitude,
    required this.isDestination,
  });

  final double latitude;
  final double longitude;

  /// True when the user chose this place; false when it is their own location.
  final bool isDestination;
}

/// The chosen [destination] if there is one, else the GPS position when both
/// its coordinates are known, else null: no position to search around.
SearchArea? resolveSearchArea({
  Place? destination,
  double? gpsLatitude,
  double? gpsLongitude,
}) {
  if (destination != null) {
    return SearchArea(
      latitude: destination.latitude,
      longitude: destination.longitude,
      isDestination: true,
    );
  }
  if (gpsLatitude == null || gpsLongitude == null) return null;
  return SearchArea(
    latitude: gpsLatitude,
    longitude: gpsLongitude,
    isDestination: false,
  );
}
