/// Helpers for the notifications that ask a landlord about availability.
class AvailabilityPrompt {
  AvailabilityPrompt._();

  /// The listing the notification asks about, or null when [payload] is not
  /// a usable availability prompt. FCM data values are always strings.
  static int? propertyIdFrom(Map<String, dynamic>? payload) {
    final type = payload?['type'];
    if (type != 'availability_check' && type != 'availability_expired') {
      return null;
    }
    final id = int.tryParse('${payload?['propertyId']}');
    return id == null || id <= 0 ? null : id;
  }
}
