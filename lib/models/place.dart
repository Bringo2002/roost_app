/// A place the user can choose as the area to search in, such as "London" or
/// "Kilimani, Nairobi". Mirrors the backend's `PlaceSearchResult`, and is also
/// the shape the chosen destination is saved in on the device.
class Place {
  const Place({
    required this.name,
    required this.latitude,
    required this.longitude,
  });

  /// Throws a [TypeError] if a field is missing or has the wrong type: a
  /// change to the backend's response is a contract problem to surface, not
  /// something to paper over with defaults.
  factory Place.fromJson(Map<String, dynamic> json) {
    return Place(
      name: json['name'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
    );
  }

  /// The geocoder's full name, e.g. "London, Greater London, England, United
  /// Kingdom". Long, but it is what tells two places called London apart.
  final String name;
  final double latitude;
  final double longitude;

  /// The part of [name] before the first comma, e.g. "London".
  String get shortName => name.split(',').first.trim();

  Map<String, dynamic> toJson() => {
    'name': name,
    'latitude': latitude,
    'longitude': longitude,
  };

  @override
  bool operator ==(Object other) =>
      other is Place &&
      other.name == name &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(name, latitude, longitude);
}
