import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/models/organisation.dart';
import 'package:roost_app/models/organisation_invitation.dart';

void main() {
  const json = <String, dynamic>{
    'id': 2,
    'organisationId': 1,
    'organisationName': null,
    'role': 'STAFF',
    'expiresAt': '2027-01-15T08:00:00.000Z',
  };

  test('reads and writes the backend shape', () {
    final invitation = OrganisationInvitation.fromJson(json);

    expect(invitation.role, OrganisationRole.staff);
    expect(invitation.name, 'An organisation');
    expect(invitation.toJson(), json);
  });
}
