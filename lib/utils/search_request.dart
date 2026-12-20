import 'dart:math' as math;

import 'package:roost_app/utils/property_search.dart';

/// Amenities GET /api/properties/filter takes as their own parameters. Any
/// other amenity word in a search (pool, gym, balcony) stays a client-side
/// check: the server does not match it.
const serverSearchAmenities = {'parking', 'wifi', 'water', 'security'};

/// A search box's text as it is compared and sent: trimmed, lowercased, runs
/// of spaces collapsed. Two texts that normalize the same are the same search,
/// so retyping the same words never starts another request.
String normalizeSearchText(String raw) =>
    raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// Query parameters for GET /api/properties/filter that come from a free-text
/// search, merged with the filter sheet's own values.
///
/// * `q` is what is left of the text once price, house type and furnishing
///   have moved into their typed parameters. It is the place and name words,
///   so a typed city stays in it. The server drops stop words and matches the
///   rest; nothing here pre-judges what it will find.
/// * A value typed in the text tightens the sheet's: the higher minimum, the
///   lower maximum. A house type typed in the text is used only while the
///   sheet leaves it on 'All'; if the two disagree the sheet wins and the
///   client-side check in PropertySearch.matches leaves nothing, as before.
/// * Parking, wifi, water and security words become their typed parameters.
///   Unfurnished and the other amenity words are not matched by the server, so
///   they stay a client-side check.
///
/// [houseType], [bedrooms], [minPrice], [maxPrice] and [furnished] are the
/// sheet's values; null or the default means "not set". '3BR+' is not a stored
/// house type: it means three or more bedrooms, so it becomes a bedrooms floor.
Map<String, String> searchFilterParams(
  String rawText, {
  String houseType = 'All',
  int bedrooms = 0,
  double? minPrice,
  double? maxPrice,
  bool furnished = false,
}) {
  final intent = PropertySearch.parse(rawText.trim());
  final params = <String, String>{};

  final type = houseType != 'All' ? houseType : (intent.houseType ?? 'All');
  if (type == '3BR+') {
    params['bedrooms'] = '${bedrooms > 3 ? bedrooms : 3}';
  } else {
    if (type != 'All') params['type'] = type;
    if (bedrooms > 0) params['bedrooms'] = '$bedrooms';
  }

  double? low = minPrice;
  final typedLow = intent.minPrice;
  if (typedLow != null) low = low == null ? typedLow : math.max(low, typedLow);
  double? high = maxPrice;
  final typedHigh = intent.maxPrice;
  if (typedHigh != null) high = high == null ? typedHigh : math.min(high, typedHigh);
  if (low != null) params['minPrice'] = '$low';
  if (high != null) params['maxPrice'] = '$high';

  if (furnished || intent.furnished) params['furnished'] = 'true';
  for (final key in intent.amenities) {
    if (serverSearchAmenities.contains(key)) params[key] = 'true';
  }

  final words = intent.remainingText;
  if (words.isNotEmpty) params['q'] = words;
  return params;
}
