import 'package:roost_app/utils/server_time.dart';

/// Where an organisation stands with verification.
enum OrganisationStatus {
  draft('DRAFT', 'Not verified'),
  pendingReview('PENDING_REVIEW', 'In review'),
  verified('VERIFIED', 'Verified'),
  rejected('REJECTED', 'Not approved'),
  suspended('SUSPENDED', 'Suspended'),
  revoked('REVOKED', 'Revoked');

  const OrganisationStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  /// Reads the backend's value. An unknown one is a contract break and throws.
  static OrganisationStatus fromApi(String value) =>
      values.firstWhere((s) => s.apiValue == value);
}

/// The signed-in person's role in an organisation.
enum OrganisationRole {
  admin('ORG_ADMIN', 'Admin'),
  manager('MANAGER', 'Manager'),
  staff('STAFF', 'Staff');

  const OrganisationRole(this.apiValue, this.label);

  final String apiValue;
  final String label;

  /// Reads the backend's value. An unknown one is a contract break and throws.
  static OrganisationRole fromApi(String value) =>
      values.firstWhere((r) => r.apiValue == value);
}

/// An organisation as one of its members sees it. Mirrors `OrganisationDto`.
class Organisation {
  const Organisation({
    required this.id,
    required this.legalName,
    this.displayName,
    this.registrationNumber,
    this.registeredCountry,
    required this.status,
    this.statusReason,
    required this.myRole,
    required this.createdAt,
  });

  factory Organisation.fromJson(Map<String, dynamic> json) {
    return Organisation(
      id: (json['id'] as num).toInt(),
      legalName: json['legalName'] as String,
      displayName: json['displayName'] as String?,
      registrationNumber: json['registrationNumber'] as String?,
      registeredCountry: json['registeredCountry'] as String?,
      status: OrganisationStatus.fromApi(json['status'] as String),
      statusReason: json['statusReason'] as String?,
      myRole: OrganisationRole.fromApi(json['myRole'] as String),
      createdAt: parseServerDateTime(json['createdAt'] as String)!,
    );
  }

  final int id;
  final String legalName;
  final String? displayName;
  final String? registrationNumber;
  final String? registeredCountry;
  final OrganisationStatus status;
  final String? statusReason;
  final OrganisationRole myRole;
  final DateTime createdAt;

  /// The name to show: the display name, else the legal name.
  String get name => displayName ?? legalName;

  Map<String, dynamic> toJson() => {
        'id': id,
        'legalName': legalName,
        'displayName': displayName,
        'registrationNumber': registrationNumber,
        'registeredCountry': registeredCountry,
        'status': status.apiValue,
        'statusReason': statusReason,
        'myRole': myRole.apiValue,
        'createdAt': createdAt.toIso8601String(),
      };
}

/// One page of the signed-in person's organisations.
class OrganisationPage {
  const OrganisationPage({required this.items, required this.hasNext});

  factory OrganisationPage.fromJson(Map<String, dynamic> json) {
    return OrganisationPage(
      items: (json['items'] as List)
          .map((e) => Organisation.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(growable: false),
      hasNext: json['hasNext'] as bool,
    );
  }

  final List<Organisation> items;
  final bool hasNext;
}
