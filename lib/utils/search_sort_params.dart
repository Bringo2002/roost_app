/// The order the Search page shows its results in.
enum SearchSort {
  nearest(null),
  recommended('recommended'),
  newest('newest'),
  priceLow('price_asc'),
  priceHigh('price_desc');

  const SearchSort(this.apiValue);

  /// The value of the `sort` request parameter. Null for [nearest], which the
  /// server infers from lat/lng when no `sort` is sent.
  final String? apiValue;
}

/// Query parameters that choose the server-side order and area for the Search
/// page's GET /api/properties/filter request.
///
/// The server's page boundaries follow whichever order it was asked for, so
/// the client must ask for the same order it displays -- otherwise "next page"
/// stops meaning "the next chunk of what is on screen".
///
/// * The position, when both lat and lng are known, is always sent. For
///   [SearchSort.nearest] it is also the order; for every other order it only
///   bounds the area that is searched, so changing the order re-sorts the same
///   set of listings instead of swapping in listings from other cities.
/// * Every order other than [SearchSort.nearest] sends its `sort` value.
Map<String, String> searchSortParams(
  SearchSort sort, {
  double? lat,
  double? lng,
}) {
  final apiValue = sort.apiValue;
  final hasPosition = lat != null && lng != null;
  return {
    if (apiValue != null) 'sort': apiValue,
    if (hasPosition) 'lat': '$lat',
    if (hasPosition) 'lng': '$lng',
  };
}
