import 'package:roost_app/services/api_service.dart';

/// A landlord's answers to "is your listing still available?".
class AvailabilityService {
  AvailabilityService._();

  /// Confirms the listing is still available, which also makes a paused one
  /// live again.
  static Future<void> confirm(int propertyId) async {
    await ApiService.post('/api/properties/$propertyId/confirm');
  }

  /// Marks the listing as rented, hiding it from search.
  static Future<void> markRented(int propertyId) async {
    await ApiService.patch('/api/properties/$propertyId/availability', {
      'available': false,
    });
  }
}
