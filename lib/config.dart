import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:roost_app/services/country_service.dart';

class AppConfig {
  static const String baseUrl = 'https://dyjtcbdnaka51.cloudfront.net';
  static const String baseurl = baseUrl;

  /// The public website. It is the single home of the privacy policy: the app
  /// opens it instead of carrying its own copy of the text, so the two can
  /// never disagree and a wording change needs no app release.
  static const String webBaseUrl = 'https://roost-web-chi.vercel.app';

  /// The privacy policy page on the website.
  static const String privacyPolicyUrl = '$webBaseUrl/privacy';

  /// Fallback map center used whenever a property has no pinned
  /// latitude/longitude yet. Was previously a hardcoded Nairobi constant
  /// duplicated across the map preview and in-app map page, which put
  /// renters in the UK or UAE looking at a map centered on Kenya. Now
  /// follows the user's selected/detected country (CountryService
  /// defaults to Kenya itself before a country is chosen, so this is
  /// always safe to read synchronously).
  static LatLng get defaultMapCenter => CountryService.instance.current.mapCenter;
}