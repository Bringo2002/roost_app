/// The order the Search page shows its results in.
enum SearchSort { nearest, recommended, newest }

/// Query parameters that choose the server-side order for the Search page's
/// GET /api/properties/filter request.
///
/// The server's page boundaries follow whichever order it was asked for, so
/// the client must ask for the same order it displays -- otherwise "next page"
/// stops meaning "the next chunk of what is on screen".
///
/// * [SearchSort.recommended]: `sort=recommended` -- the server orders by its
///   stored ranking score. It ignores location in that mode, so lat/lng are
///   left out.
/// * [SearchSort.newest]: no lat/lng, so the server falls back to newest-first.
/// * [SearchSort.nearest]: lat/lng when both are known, so the server orders
///   nearest first; nothing when the user's position is unknown.
Map<String, String> searchSortParams(
  SearchSort sort, {
  double? lat,
  double? lng,
}) {
  switch (sort) {
    case SearchSort.recommended:
      return const {'sort': 'recommended'};
    case SearchSort.newest:
      return const {};
    case SearchSort.nearest:
      if (lat == null || lng == null) return const {};
      return {'lat': '$lat', 'lng': '$lng'};
  }
}
