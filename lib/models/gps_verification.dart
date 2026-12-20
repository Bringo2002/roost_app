/// The part of the `POST /api/properties/{id}/verify-gps` response the client
/// reads: the property's two verification flags after the server recomputed
/// them. The body is the full `PropertyResponseDto`; nothing else in it is
/// used here.
///
/// Strict: a missing or non-bool flag throws a [FormatException] naming it,
/// instead of defaulting to false and leaving the card's badge wrong.
class GpsVerification {
  final bool verified;
  final bool gpsVerified;

  const GpsVerification({required this.verified, required this.gpsVerified});

  factory GpsVerification.fromJson(Map<String, dynamic> json) {
    return GpsVerification(
      verified: _requireBool(json, 'verified'),
      gpsVerified: _requireBool(json, 'gpsVerified'),
    );
  }
}

bool _requireBool(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is bool) return value;
  final got = value == null ? 'missing or null' : value.runtimeType.toString();
  throw FormatException("verify-gps response: '$key' must be a bool, got $got");
}
