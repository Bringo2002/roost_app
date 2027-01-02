import 'package:roost_app/models/organisation.dart';
import 'package:roost_app/utils/server_time.dart';

/// An open invitation to join an organisation. Mirrors `InvitationDto`.
class OrganisationInvitation {
  const OrganisationInvitation({
    required this.id,
    required this.organisationId,
    this.organisationName,
    required this.role,
    required this.expiresAt,
  });

  factory OrganisationInvitation.fromJson(Map<String, dynamic> json) {
    return OrganisationInvitation(
      id: (json['id'] as num).toInt(),
      organisationId: (json['organisationId'] as num).toInt(),
      organisationName: json['organisationName'] as String?,
      role: OrganisationRole.fromApi(json['role'] as String),
      expiresAt: parseServerDateTime(json['expiresAt'] as String)!,
    );
  }

  final int id;
  final int organisationId;
  final String? organisationName;
  final OrganisationRole role;
  final DateTime expiresAt;

  /// The organisation's name, or a neutral label when it has none.
  String get name => organisationName ?? 'An organisation';

  Map<String, dynamic> toJson() => {
        'id': id,
        'organisationId': organisationId,
        'organisationName': organisationName,
        'role': role.apiValue,
        'expiresAt': expiresAt.toIso8601String(),
      };
}

/// One page of invitations to the signed-in person.
class InvitationPage {
  const InvitationPage({required this.items, required this.hasNext});

  factory InvitationPage.fromJson(Map<String, dynamic> json) {
    return InvitationPage(
      items: (json['items'] as List)
          .map((e) => OrganisationInvitation.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(growable: false),
      hasNext: json['hasNext'] as bool,
    );
  }

  final List<OrganisationInvitation> items;
  final bool hasNext;
}
