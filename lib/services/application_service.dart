import 'package:roost_app/models/application_request.dart';
import 'package:roost_app/services/api_service.dart';

/// Applying for a listing.
///
/// Reading and updating applications still goes through [ApiService]
/// directly from the pages that show them; this only covers submitting one.
class ApplicationService {
  ApplicationService._();

  /// Submits [request] as the signed-in user.
  ///
  /// Completes when the host's listing has the application. Throws an
  /// [ApiException] whose message is the backend's reason when it refuses
  /// (for example "You have already applied for this property"), or a
  /// connection or timeout message when the request never got through.
  static Future<void> submit(ApplicationRequest request) async {
    await ApiService.post('/api/applications', request.toJson());
  }
}
