import 'package:roost_app/models/organisation.dart';
import 'package:roost_app/services/api_service.dart';

/// Registering and reading organisations.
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
}
