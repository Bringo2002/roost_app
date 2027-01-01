import 'package:roost_app/models/place.dart';
import 'package:roost_app/services/api_service.dart';

/// Looks up places by name, to choose where to search for homes.
class PlaceSearchService {
  PlaceSearchService._();

  /// Up to five places matching [query], best match first; empty when nothing
  /// matches. [countryCode] is an optional two-letter code that limits the
  /// search to one country. Throws [ApiException] on failure: 400 for text the
  /// server will not accept, 429 when the user has searched too often, 503 when
  /// the lookup is busy or unavailable.
  static Future<List<Place>> search(String query, {String? countryCode}) async {
    final params = <String, String>{
      'q': query,
      if (countryCode != null) 'country': countryCode,
    };
    final queryString = params.entries
        .map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}')
        .join('&');
    final body = await ApiService.get('/api/places/search?$queryString');
    return (body as List<dynamic>)
        .map((json) => Place.fromJson(json as Map<String, dynamic>))
        .toList();
  }
}
