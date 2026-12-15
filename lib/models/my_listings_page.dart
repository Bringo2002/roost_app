import 'package:roost_app/models/property.dart';

/// Whole-portfolio listing counts from `GET /api/v2/properties/my-listings`
/// (Roost: `MyListingsPageResponse.Counts`).
///
/// Parsing is deliberately strict, unlike most models in this folder: a
/// missing or mistyped field throws a [FormatException] instead of
/// defaulting to 0. A silent default would show a plausible-looking but
/// wrong number ("0 verified") after a backend rename; a thrown error
/// surfaces the contract break where it can be seen and fixed.
class ListingCounts {
  final int total;
  final int drafts;
  final int available;
  final int rented;
  final int verified;

  const ListingCounts({
    required this.total,
    required this.drafts,
    required this.available,
    required this.rented,
    required this.verified,
  });

  factory ListingCounts.fromJson(Map<String, dynamic> json) {
    return ListingCounts(
      total: _requireInt(json, 'total', 'counts'),
      drafts: _requireInt(json, 'drafts', 'counts'),
      available: _requireInt(json, 'available', 'counts'),
      rented: _requireInt(json, 'rented', 'counts'),
      verified: _requireInt(json, 'verified', 'counts'),
    );
  }
}

/// One page of `GET /api/v2/properties/my-listings` (Roost:
/// `MyListingsPageResponse`):
///
/// ```json
/// {
///   "items":   [ PropertyListItemDto, ... ],
///   "page":    0,
///   "size":    20,
///   "hasNext": true,
///   "counts":  { "total": 42, "drafts": 3, "available": 30,
///                "rented": 9, "verified": 25 }
/// }
/// ```
///
/// Strict like [ListingCounts]: any missing or mistyped envelope field
/// throws a [FormatException]. Each item is still parsed by
/// [Property.fromJson], which tolerates the slim list-item shape by
/// defaulting the fields that shape omits -- a dedicated list-item model
/// is a separate change.
class MyListingsPage {
  final List<Property> items;
  final int page;
  final int size;
  final bool hasNext;
  final ListingCounts counts;

  const MyListingsPage({
    required this.items,
    required this.page,
    required this.size,
    required this.hasNext,
    required this.counts,
  });

  factory MyListingsPage.fromJson(Map<String, dynamic> json) {
    final rawItems = _requireList(json, 'items', 'response');
    final items = <Property>[];
    for (var i = 0; i < rawItems.length; i++) {
      final raw = rawItems[i];
      if (raw is! Map<String, dynamic>) {
        throw FormatException(
            "my-listings response: 'items[$i]' must be an object, got ${raw.runtimeType}");
      }
      items.add(Property.fromJson(raw));
    }
    return MyListingsPage(
      items: items,
      page: _requireInt(json, 'page', 'response'),
      size: _requireInt(json, 'size', 'response'),
      hasNext: _requireBool(json, 'hasNext', 'response'),
      counts: ListingCounts.fromJson(_requireMap(json, 'counts', 'response')),
    );
  }
}

/// One row of `GET /api/v2/properties/my-listings` (Roost:
/// `PropertyListItemDto`), field for field.
///
/// Strict like [MyListingsPage]: a missing or mistyped field throws a
/// [FormatException] naming it, instead of being defaulted. Which fields
/// may be null follows the backend, not convenience: `title`, `location`
/// and `type` are nullable columns (a draft can lack them), and
/// `imageUrl`, `listedAt`, `endorsementToken` and the `ownerVerify*` pair
/// are optional. Those keys must still be present, so a rename is caught.
/// `status` is NOT NULL in the database and `managerRole` is filled in by
/// the DTO, so neither can be null.
class PropertyListItem {
  final int id;
  final String? title;
  final String? location;
  final double price;
  final int bedrooms;
  final String? type;
  final bool available;
  final String? imageUrl;
  final bool verified;
  final bool gpsVerified;
  final String status;
  final DateTime? listedAt;
  final bool landlordEndorsed;
  final String? endorsementToken;
  final String? ownerVerifyName;
  final String? ownerVerifyPhone;
  final String managerRole;

  const PropertyListItem({
    required this.id,
    required this.title,
    required this.location,
    required this.price,
    required this.bedrooms,
    required this.type,
    required this.available,
    required this.imageUrl,
    required this.verified,
    required this.gpsVerified,
    required this.status,
    required this.listedAt,
    required this.landlordEndorsed,
    required this.endorsementToken,
    required this.ownerVerifyName,
    required this.ownerVerifyPhone,
    required this.managerRole,
  });

  bool get isDirectLandlord => managerRole == 'LANDLORD';

  /// A copy with the fields the dashboard changes locally (after an
  /// optimistic toggle or publish, or a GPS verification).
  PropertyListItem copyWith({
    bool? available,
    String? status,
    bool? verified,
    bool? gpsVerified,
  }) {
    return PropertyListItem(
      id: id,
      title: title,
      location: location,
      price: price,
      bedrooms: bedrooms,
      type: type,
      available: available ?? this.available,
      imageUrl: imageUrl,
      verified: verified ?? this.verified,
      gpsVerified: gpsVerified ?? this.gpsVerified,
      status: status ?? this.status,
      listedAt: listedAt,
      landlordEndorsed: landlordEndorsed,
      endorsementToken: endorsementToken,
      ownerVerifyName: ownerVerifyName,
      ownerVerifyPhone: ownerVerifyPhone,
      managerRole: managerRole,
    );
  }

  /// [where] names this row in error messages, e.g. `items[3]`.
  factory PropertyListItem.fromJson(
    Map<String, dynamic> json, {
    String where = 'item',
  }) {
    return PropertyListItem(
      id: _requireInt(json, 'id', where),
      title: _optionalString(json, 'title', where),
      location: _optionalString(json, 'location', where),
      price: _requireDouble(json, 'price', where),
      bedrooms: _requireInt(json, 'bedrooms', where),
      type: _optionalString(json, 'type', where),
      available: _requireBool(json, 'available', where),
      imageUrl: _optionalString(json, 'imageUrl', where),
      verified: _requireBool(json, 'verified', where),
      gpsVerified: _requireBool(json, 'gpsVerified', where),
      status: _requireString(json, 'status', where),
      listedAt: _optionalDateTime(json, 'listedAt', where),
      landlordEndorsed: _requireBool(json, 'landlordEndorsed', where),
      endorsementToken: _optionalString(json, 'endorsementToken', where),
      ownerVerifyName: _optionalString(json, 'ownerVerifyName', where),
      ownerVerifyPhone: _optionalString(json, 'ownerVerifyPhone', where),
      managerRole: _requireString(json, 'managerRole', where),
    );
  }
}

Never _fail(String where, String key, String expected, Object? actual) {
  final got =
      actual == null ? 'missing or null' : actual.runtimeType.toString();
  throw FormatException(
      "my-listings response: '$where.$key' must be $expected, got $got");
}

int _requireInt(Map<String, dynamic> json, String key, String where) {
  final value = json[key];
  if (value is int) return value;
  _fail(where, key, 'an int', value);
}

bool _requireBool(Map<String, dynamic> json, String key, String where) {
  final value = json[key];
  if (value is bool) return value;
  _fail(where, key, 'a bool', value);
}

List<dynamic> _requireList(
    Map<String, dynamic> json, String key, String where) {
  final value = json[key];
  if (value is List) return value;
  _fail(where, key, 'a list', value);
}

Map<String, dynamic> _requireMap(
    Map<String, dynamic> json, String key, String where) {
  final value = json[key];
  if (value is Map<String, dynamic>) return value;
  _fail(where, key, 'an object', value);
}

double _requireDouble(Map<String, dynamic> json, String key, String where) {
  final value = json[key];
  if (value is num) return value.toDouble();
  _fail(where, key, 'a number', value);
}

String _requireString(Map<String, dynamic> json, String key, String where) {
  final value = json[key];
  if (value is String) return value;
  _fail(where, key, 'a string', value);
}

/// A string the backend may send as null. The key itself must be present.
String? _optionalString(Map<String, dynamic> json, String key, String where) {
  final value = json[key];
  if (value is String) return value;
  if (value == null && json.containsKey(key)) return null;
  _fail(where, key, 'a string or null', value);
}

/// An ISO-8601 date-time the backend may send as null. The key itself must
/// be present.
DateTime? _optionalDateTime(
    Map<String, dynamic> json, String key, String where) {
  final value = json[key];
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed;
  } else if (value == null && json.containsKey(key)) {
    return null;
  }
  _fail(where, key, 'an ISO-8601 date-time or null', value);
}
