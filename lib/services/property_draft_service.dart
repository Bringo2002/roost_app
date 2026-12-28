import 'package:roost_app/models/property.dart';
import 'package:roost_app/models/property_verification.dart';
import 'package:roost_app/services/api_error_reporting.dart';
import 'package:roost_app/services/api_service.dart';

/// Saves a property listing: creates it on the first save and updates it on
/// every save after that.
///
/// Lives outside AddPropertyPage so the create-or-update decision can be
/// tested without building the whole page.
class PropertyDraftService {
  /// The `status` to send when saving progress (autosave, the Save button,
  /// location capture) rather than publishing.
  ///
  /// A new listing is saved as a `DRAFT`. A listing that is being edited keeps
  /// the status it already has: the backend overwrites the whole listing on
  /// every save, so sending `DRAFT` for a live listing would silently take it
  /// off the market. The status must be sent explicitly rather than omitted,
  /// because the backend treats a missing status as `PUBLISHED`.
  static String statusForProgressSave(String? editingStatus) =>
      editingStatus ?? 'DRAFT';

  /// Persists [payload] and returns the id of the saved property, or null if
  /// the server did not return one. See [saveDraft] for how it behaves.
  static Future<int?> save(
    int? draftId,
    Map<String, dynamic> payload, {
    String? clientRequestId,
  }) async =>
      (await saveDraft(draftId, payload, clientRequestId: clientRequestId)).id;

  /// Persists [payload] and reports what the server says about the saved
  /// listing: its id, and its verification state.
  ///
  /// With a [draftId] the existing property is updated. If the server says
  /// that property no longer exists (for example it was deleted from another
  /// device), a new one is created instead so the landlord's work is not lost.
  /// Any other failure is rethrown.
  ///
  /// [clientRequestId] is sent only when the listing is created, never on an
  /// update. If the create succeeds on the server but its answer is lost (a
  /// timeout, a dropped connection), the next save has no id yet and creates
  /// again; with the same key the server recognises it and saves onto the
  /// listing it already made, instead of making a second one.
  ///
  /// The verification state matters because a save can clear a verification
  /// (changing the address or moving the pin does), so the caller has to show
  /// what the server now says rather than what it remembers.
  static Future<SavedDraft> saveDraft(
    int? draftId,
    Map<String, dynamic> payload, {
    String? clientRequestId,
  }) async {
    var currentId = draftId;
    if (currentId != null) {
      Object? updated;
      var wasUpdated = false;
      try {
        updated = await ApiService.put('/api/properties/$currentId', payload);
        wasUpdated = true;
      } on ApiException catch (e) {
        // Branch on the status, not the message text: any failure whose
        // wording merely mentions "not found" or "404" (a validation error,
        // an upstream error) used to be mistaken for a deleted draft.
        if (e.statusCode == 404) {
          currentId = null;
        } else {
          rethrow;
        }
      } catch (_) {
        // Fall back to POST if unknown client-side error
      }
      // Read outside the try above: a malformed verification must surface as
      // an error, not be mistaken for a failed update and POSTed again as a
      // duplicate listing.
      if (wasUpdated) {
        return SavedDraft(
            id: currentId,
            verification: _verificationOf(updated),
            listing: _listingOf(updated));
      }
    }
    final result = await ApiService.post(
      '/api/properties',
      clientRequestId == null
          ? payload
          : {...payload, 'clientRequestId': clientRequestId},
    );
    final newId = result is Map ? result['id'] as int? : null;
    return SavedDraft(
        id: newId ?? currentId,
        verification: _verificationOf(result),
        listing: _listingOf(result));
  }

  /// The `verification` object of an owner response, or null when the
  /// response carries none.
  static PropertyVerification? _verificationOf(Object? response) {
    if (response is! Map || response['verification'] is! Map) return null;
    return PropertyVerification.fromJson(
        Map<String, dynamic>.from(response['verification'] as Map));
  }

  /// The listing in an owner response, or null when the response holds none.
  ///
  /// An unreadable listing is reported rather than thrown: the save has
  /// already succeeded, and failing here would tell the landlord it had not.
  static Property? _listingOf(Object? response) {
    if (response is! Map || response['title'] is! String) return null;
    try {
      return Property.fromJson(Map<String, dynamic>.from(response));
    } catch (e, stack) {
      ApiErrorReporting.reportCaught('SAVE', '/api/properties', e, stack);
      return null;
    }
  }
}

/// What [PropertyDraftService.saveDraft] reports about a saved listing.
class SavedDraft {
  /// Creates a result.
  const SavedDraft({required this.id, this.verification, this.listing});

  /// The saved property's id, or null if the server did not return one.
  final int? id;

  /// The backend's verification state for the listing right after the save,
  /// or null when the response did not carry one.
  final PropertyVerification? verification;

  /// The listing as the backend stored it, or null when the response did not
  /// carry a readable one.
  final Property? listing;
}
