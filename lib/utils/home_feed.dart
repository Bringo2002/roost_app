import 'package:roost_app/models/property.dart';
import 'package:roost_app/services/listing_event_service.dart';

/// Which list the home screen is showing.
enum HomeFeedMode {
  /// Ranked by the areas the user's activity points at, wherever they are.
  forYou(ListingEventSource.homeForYou),

  /// Nearest to the user first, or newest first when their position is unknown.
  nearby(ListingEventSource.homeNearby);

  const HomeFeedMode(this.eventSource);

  /// The source reported with impressions and clicks from this list.
  final ListingEventSource eventSource;
}

/// The query string for one page of the home feed, `GET /api/properties?...`.
///
/// [lat] and [lng] are sent only when both are known. For You adds
/// `sort=for_you`; the server falls back to the plain feed for a user with no
/// activity yet, so the request is the same either way.
String buildHomeFeedQuery({
  required HomeFeedMode mode,
  required int page,
  required int size,
  double? lat,
  double? lng,
}) {
  final params = <String, String>{'page': '$page', 'size': '$size'};
  if (lat != null && lng != null) {
    params['lat'] = '$lat';
    params['lng'] = '$lng';
  }
  if (mode == HomeFeedMode.forYou) {
    params['sort'] = 'for_you';
  }
  return params.entries
      .map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}')
      .join('&');
}

/// Appends [incoming] to [existing] without repeating a listing that is
/// already there.
///
/// A For You ranking shifts as the user scrolls, because listings they have
/// just been shown are moved down, so a later page can contain one an earlier
/// page already showed. Listings without an id cannot be compared and are kept.
List<Property> mergeFeedPage(List<Property> existing, List<Property> incoming) {
  final seen = <int>{
    for (final p in existing)
      if (p.id != null) p.id!,
  };
  return [
    ...existing,
    for (final p in incoming)
      if (p.id == null || seen.add(p.id!)) p,
  ];
}
