import 'package:roost_app/models/organisation.dart';
import 'package:roost_app/models/organisation_invitation.dart';
import 'package:roost_app/services/api_service.dart';

/// Organisations and invitations to them.
///
/// Failures throw [ApiException]. A 404 from [mine] means the server has
/// organisations switched off.
class OrganisationService {
  OrganisationService._();

  /// The organisations you belong to, newest membership first.
  static Future<OrganisationPage> mine({int page = 0}) async {
    final data = await ApiService.get('/api/organisations/mine?page=$page');
    return OrganisationPage.fromJson(Map<String, dynamic>.from(data as Map));
  }

  /// Registers an organisation with you as its admin. Blank optional values
  /// are left out.
  static Future<Organisation> create({
    required String legalName,
    String? displayName,
    String? registrationNumber,
    String? registeredCountry,
  }) async {
    final body = <String, dynamic>{'legalName': legalName.trim()};
    void addIfFilled(String key, String? value) {
      final trimmed = value?.trim() ?? '';
      if (trimmed.isNotEmpty) body[key] = trimmed;
    }

    addIfFilled('displayName', displayName);
    addIfFilled('registrationNumber', registrationNumber);
    addIfFilled('registeredCountry', registeredCountry);
    final data = await ApiService.post('/api/organisations', body);
    return Organisation.fromJson(Map<String, dynamic>.from(data as Map));
  }

  /// Whether your phone number is verified. Invitations are matched on it, and
  /// the server lists none until it is.
  static Future<bool> hasVerifiedPhone() async {
    final data = await ApiService.get('/api/users/me');
    return (data as Map)['phoneVerified'] as bool;
  }

  /// Open invitations to your verified number.
  static Future<InvitationPage> myInvitations({int page = 0}) async {
    final data = await ApiService.get('/api/invitations/mine?page=$page');
    return InvitationPage.fromJson(Map<String, dynamic>.from(data as Map));
  }

  /// Joins the organisation that sent invitation [id].
  static Future<void> accept(int id) async {
    await ApiService.post('/api/invitations/$id/accept');
  }
}
