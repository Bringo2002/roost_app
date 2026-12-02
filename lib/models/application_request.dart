/// The body of `POST /api/applications`: what a tenant tells the host when
/// applying for a listing.
///
/// Only [propertyId] and [fullName] are required by the backend. The other
/// fields are optional, and a field left null is left out of the request so
/// the backend applies its own default (empty text, zero income).
class ApplicationRequest {
  /// Creates a request to apply for the listing [propertyId] as [fullName].
  const ApplicationRequest({
    required this.propertyId,
    required this.fullName,
    this.nationalId,
    this.employmentStatus,
    this.monthlyIncome,
  });

  /// The longest text the backend accepts in [fullName], [nationalId] and
  /// [employmentStatus]; longer values are rejected with a 400.
  static const int maxTextLength = 255;

  /// The listing being applied for.
  final int propertyId;

  /// The applicant's full name. Required and not blank.
  final String fullName;

  /// The applicant's national ID number, if they choose to give it.
  final String? nationalId;

  /// The applicant's employment status, if they choose to give it.
  final String? employmentStatus;

  /// The applicant's monthly income, if they choose to give it. Never negative.
  final double? monthlyIncome;

  /// The JSON the backend expects, with unset optional fields left out.
  Map<String, dynamic> toJson() {
    final nationalId = this.nationalId;
    final employmentStatus = this.employmentStatus;
    final monthlyIncome = this.monthlyIncome;
    return {
      'propertyId': propertyId,
      'fullName': fullName,
      if (nationalId != null) 'nationalId': nationalId,
      if (employmentStatus != null) 'employmentStatus': employmentStatus,
      if (monthlyIncome != null) 'monthlyIncome': monthlyIncome,
    };
  }
}
