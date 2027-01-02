import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/models/organisation.dart';

void main() {
  const json = <String, dynamic>{
    'id': 1,
    'legalName': 'Acme Property Ltd',
    'displayName': null,
    'registrationNumber': null,
    'registeredCountry': 'KE',
    'status': 'DRAFT',
    'statusReason': null,
    'myRole': 'ORG_ADMIN',
    'createdAt': '2027-01-01T08:00:00.000Z',
  };

  test('reads and writes the backend shape', () {
    final organisation = Organisation.fromJson(json);

    expect(organisation.status, OrganisationStatus.draft);
    expect(organisation.myRole, OrganisationRole.admin);
    expect(organisation.name, 'Acme Property Ltd');
    expect(organisation.toJson(), json);
  });

  test('an unknown status is a contract break', () {
    expect(() => Organisation.fromJson({...json, 'status': 'NEW'}), throwsStateError);
  });
}
