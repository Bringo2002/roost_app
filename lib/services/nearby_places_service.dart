import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:roost_app/models/property.dart';
import 'package:roost_app/services/api_error_reporting.dart';

/// Client-side source of nearby amenities for the categories the backend's
/// `nearbyFacilities` field does not cover (it has no bank, restaurant,
/// police, bus station or petrol station, and nothing at all for a listing
/// that was never GPS-verified). Uses the Google Maps Places API (Nearby
/// Search) around a property's coordinates.
///
/// Results are mapped to [NearbyFacility] objects so they plug into the
/// existing chip UI without changes upstream. Each place type is queried
/// individually, all at once, and the closest result per category is kept,
/// capped at a 2 km radius so only genuinely walkable/nearby places appear.
/// Use [fillMissing] to complete a list the backend already supplied.
class NearbyPlacesService {
  NearbyPlacesService._();

  /// Google Places (web service) API key, supplied at build time:
  ///
  ///     flutter build appbundle --dart-define=PLACES_API_KEY=<key>
  ///
  /// It is deliberately NOT committed to the repository. When it is absent
  /// the client-side fallback is simply off and the "Nearby" section shows
  /// whatever the backend returned. Use a key that is separate from the
  /// Maps SDK key in the manifest, restricted to the Places API only, with
  /// a quota and billing alert. Anything compiled into an app can be
  /// extracted, so a backend proxy is the longer-term fix.
  static const String _apiKey = String.fromEnvironment('PLACES_API_KEY');

  /// Replaces the compile-time key. For tests.
  @visibleForTesting
  static String? apiKeyOverride;

  static String get _key => apiKeyOverride ?? _apiKey;

  // How failures are named in crash reports. Never the real URL, which
  // carries the API key.
  static const String _reportedEndpoint = '/maps/places/nearby-search';

  static const String _baseUrl =
      'https://maps.googleapis.com/maps/api/place/nearbysearch/json';

  /// Farthest a place may be, in meters, and still be shown. 2 km keeps
  /// results relevant to renters evaluating walkability.
  static const int _radiusMeters = 2000;

  /// Place types to query and their mapping to [NearbyFacility.category].
  /// Each entry is `(Google Places type, category key)`. The category key
  /// drives the icon and label in [NearbyFacilityChip].
  static const List<(String, String)> _placeTypes = [
    ('supermarket', 'supermarket'),
    ('pharmacy', 'pharmacy'),
    ('shopping_mall', 'mall'),
    ('hospital', 'hospital'),
    ('school', 'school'),
    ('bus_station', 'bus_station'),
    ('bank', 'bank'),
    ('restaurant', 'restaurant'),
    ('police', 'police'),
    ('gas_station', 'gas_station'),
  ];

  /// How long to wait for Google on each request.
  static const Duration _requestTimeout = Duration(seconds: 5);

  /// In-memory cache of answered lookups, keyed by `"$lat,$lng|$category"`,
  /// to avoid redundant HTTP requests when the user navigates back to the
  /// same listing. A category Google answered with "nothing within range"
  /// is stored as null so it is not asked again. A request that failed is
  /// not stored at all, so it is retried the next time.
  static final Map<String, NearbyFacility?> _cache = {};

  /// HTTP client — overridable for tests.
  @visibleForTesting
  static http.Client client = http.Client();

  /// Completes [known], the facilities the backend supplied, with the
  /// categories it lacks, taken from Google Places. Categories [known]
  /// already has are not requested, so a listing with full backend data
  /// costs less and its server-side entries are never replaced.
  ///
  /// Returns [known] unchanged when Google adds nothing. Never throws.
  static Future<List<NearbyFacility>> fillMissing({
    required double latitude,
    required double longitude,
    required List<NearbyFacility> known,
  }) async {
    final extra = await fetch(
      latitude: latitude,
      longitude: longitude,
      excludeCategories: {for (final f in known) f.category},
    );
    if (extra.isEmpty) return known;
    return [...known, ...extra]
      ..sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
  }

  /// Fetches nearby amenities for the given coordinates, skipping any
  /// category in [excludeCategories]. Returns the closest place per
  /// category, sorted by distance. All categories are requested at once,
  /// and answers are cached in memory so reopening the same listing
  /// doesn't re-fetch.
  ///
  /// Never throws — any network or parsing failure silently yields no
  /// entry for that category, which just means its chip is not shown.
  static Future<List<NearbyFacility>> fetch({
    required double latitude,
    required double longitude,
    Set<String> excludeCategories = const {},
  }) async {
    final wanted = [
      for (final type in _placeTypes)
        if (!excludeCategories.contains(type.$2)) type,
    ];
    if (wanted.isEmpty) return const [];

    if (_key.isEmpty) {
      // A release build made without the key quietly loses this feature.
      ApiErrorReporting.reportExternalStatus(
        'GET',
        _reportedEndpoint,
        'NO_API_KEY',
        StackTrace.current,
      );
      return const [];
    }

    // Query each place type individually so we get the closest of each
    // category, not just the globally closest places.
    final answers = await Future.wait([
      for (final (placeType, category) in wanted)
        _closest(latitude, longitude, placeType, category),
    ]);

    // Sort by distance — closest amenity first.
    return [
      for (final answer in answers)
        if (answer != null) answer,
    ]..sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
  }

  /// The closest place of one type, or null when there is none in range or
  /// the request failed. Failures are reported and are never cached.
  static Future<NearbyFacility?> _closest(
    double latitude,
    double longitude,
    String placeType,
    String category,
  ) async {
    final cacheKey =
        '${latitude.toStringAsFixed(5)},${longitude.toStringAsFixed(5)}|$category';
    if (_cache.containsKey(cacheKey)) return _cache[cacheKey];

    try {
      // rankby=distance makes Google list the nearest place first. The
      // default ranking is by prominence, which can put a famous place
      // 1.9 km away ahead of a small one next door. It cannot be combined
      // with a radius, so the range is enforced below.
      final uri = Uri.parse(_baseUrl).replace(queryParameters: {
        'location': '$latitude,$longitude',
        'rankby': 'distance',
        'type': placeType,
        'key': _key,
      });

      final response = await client.get(uri).timeout(_requestTimeout);

      if (response.statusCode != 200) {
        ApiErrorReporting.reportExternalStatus(
          'GET',
          _reportedEndpoint,
          'HTTP ${response.statusCode}',
          StackTrace.current,
        );
        return null;
      }

      final body = jsonDecode(response.body);
      if (body is Map && body['status'] == 'ZERO_RESULTS') {
        return _cache[cacheKey] = null;
      }
      if (body is! Map || body['status'] != 'OK') {
        _reportPlacesStatus(body);
        return null;
      }

      return _cache[cacheKey] =
          _nearestInRange(body['results'], latitude, longitude, category);
    } catch (e, stack) {
      ApiErrorReporting.reportCaught('GET', _reportedEndpoint, e, stack);
      debugPrint('NearbyPlacesService: failed to fetch $placeType — $e');
      // Best-effort per category: skip this one, the rest still count.
      return null;
    }
  }

  /// The nearest named place among [places] within [_radiusMeters], or
  /// null. Measures every result rather than trusting Google's order, and
  /// skips ones without a name or a position.
  static NearbyFacility? _nearestInRange(
    Object? places,
    double latitude,
    double longitude,
    String category,
  ) {
    if (places is! List) return null;

    NearbyFacility? best;
    for (final place in places) {
      if (place is! Map) continue;
      final name = place['name']?.toString() ?? '';
      if (name.isEmpty) continue;

      final geometry = place['geometry'];
      final location = geometry is Map ? geometry['location'] : null;
      final placeLat = location is Map ? location['lat'] : null;
      final placeLng = location is Map ? location['lng'] : null;
      if (placeLat is! num || placeLng is! num) continue;

      final distanceMeters = _haversineDistance(
        latitude, longitude,
        placeLat.toDouble(), placeLng.toDouble(),
      );

      // Skip places beyond our radius.
      if (distanceMeters > _radiusMeters) continue;

      if (best == null || distanceMeters < best.distanceMeters) {
        best = NearbyFacility(
          name: name,
          category: category,
          distanceMeters: distanceMeters,
          latitude: placeLat.toDouble(),
          longitude: placeLng.toDouble(),
        );
      }
    }
    return best;
  }

  /// Google answers 200 and says what went wrong in `status`. ZERO_RESULTS is
  /// a normal answer. REQUEST_DENIED or OVER_QUERY_LIMIT mean the key or the
  /// quota is broken for every user. Only a status that looks like one of
  /// Google's own codes is passed on.
  static void _reportPlacesStatus(Object? body) {
    final status = body is Map ? body['status'] : null;
    if (status == 'ZERO_RESULTS') return;
    final isCode = status is String && RegExp(r'^[A-Z_]{1,40}$').hasMatch(status);
    ApiErrorReporting.reportExternalStatus(
      'GET',
      _reportedEndpoint,
      isCode ? status : 'UNREADABLE',
      StackTrace.current,
    );
  }

  /// Haversine distance between two lat/lng pairs, in meters.
  static double _haversineDistance(
    double lat1, double lon1,
    double lat2, double lon2,
  ) {
    const earthRadiusM = 6371000.0;
    final dLat = _toRadians(lat2 - lat1);
    final dLon = _toRadians(lon2 - lon1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_toRadians(lat1)) *
            math.cos(_toRadians(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusM * c;
  }

  static double _toRadians(double degrees) => degrees * math.pi / 180;

  /// Clears the in-memory cache. Useful for tests.
  @visibleForTesting
  static void clearCache() => _cache.clear();
}
