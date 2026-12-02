import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/l10n/property_labels.dart';
import 'package:roost_app/models/property.dart';

Property _property({
  int bedrooms = 1,
  String houseType = 'BEDSITTER',
  String managerRole = 'LANDLORD',
  bool endorsed = false,
}) {
  return Property(
    title: 'Test listing',
    description: 'Test',
    location: 'Nairobi',
    price: 20000,
    bedrooms: bedrooms,
    type: 'RENTAL',
    landlordPhone: '+254712345678',
    available: true,
    houseType: houseType,
    managerRole: managerRole,
    landlordEndorsed: endorsed,
  );
}

void main() {
  group('Property.bedroomLabel (English)', () {
    late AppLocalizations l10n;

    setUpAll(() async {
      l10n = await AppLocalizations.delegate.load(const Locale('en'));
    });

    test('singular and plural bedroom counts', () {
      expect(_property(bedrooms: 1).bedroomLabel(l10n), '1 bed');
      expect(_property(bedrooms: 3).bedroomLabel(l10n), '3 beds');
    });

    test('zero bedrooms uses the house type', () {
      expect(_property(bedrooms: 0, houseType: 'BEDSITTER').bedroomLabel(l10n), 'Bedsitter');
      expect(_property(bedrooms: 0, houseType: 'bedsitter').bedroomLabel(l10n), 'Bedsitter');
      expect(_property(bedrooms: 0, houseType: 'STUDIO').bedroomLabel(l10n), 'Studio');
    });

    test('zero bedrooms with an unknown house type falls back to Studio', () {
      expect(_property(bedrooms: 0, houseType: 'MANSION').bedroomLabel(l10n), 'Studio');
    });
  });

  group('Property.bedroomLabel (Swahili)', () {
    late AppLocalizations l10n;

    setUpAll(() async {
      l10n = await AppLocalizations.delegate.load(const Locale('sw'));
    });

    test('is actually translated, not the English fallback', () {
      expect(_property(bedrooms: 1).bedroomLabel(l10n), 'chumba 1');
      expect(_property(bedrooms: 3).bedroomLabel(l10n), 'vyumba 3');
    });
  });

  group('Property.managementRoleLabel', () {
    late AppLocalizations en;
    late AppLocalizations sw;

    setUpAll(() async {
      en = await AppLocalizations.delegate.load(const Locale('en'));
      sw = await AppLocalizations.delegate.load(const Locale('sw'));
    });

    test('English wording for every role', () {
      expect(_property(managerRole: 'LANDLORD').managementRoleLabel(en), 'Direct Owner');
      expect(_property(managerRole: 'CARETAKER').managementRoleLabel(en), 'Caretaker Managed');
      expect(_property(managerRole: 'CARETAKER', endorsed: true).managementRoleLabel(en), 'Landlord Endorsed Caretaker');
      expect(_property(managerRole: 'AGENT').managementRoleLabel(en), 'Authorized Agent');
      expect(_property(managerRole: 'AGENT', endorsed: true).managementRoleLabel(en), 'Landlord Endorsed Agent');
    });

    test('a direct owner is never shown as endorsed', () {
      expect(_property(managerRole: 'LANDLORD', endorsed: true).managementRoleLabel(en), 'Direct Owner');
    });

    test('every role is actually translated, and each reads differently', () {
      final labels = {
        _property(managerRole: 'LANDLORD').managementRoleLabel(sw),
        _property(managerRole: 'CARETAKER').managementRoleLabel(sw),
        _property(managerRole: 'CARETAKER', endorsed: true).managementRoleLabel(sw),
        _property(managerRole: 'AGENT').managementRoleLabel(sw),
        _property(managerRole: 'AGENT', endorsed: true).managementRoleLabel(sw),
      };
      expect(labels, hasLength(5));
      expect(labels, contains('Mmiliki wa Moja kwa Moja'));
      expect(labels, isNot(contains('Direct Owner')));
    });
  });

  group('Property.shareText', () {
    late AppLocalizations en;
    late AppLocalizations sw;

    setUpAll(() async {
      en = await AppLocalizations.delegate.load(const Locale('en'));
      sw = await AppLocalizations.delegate.load(const Locale('sw'));
    });

    test('puts title, price, location and link on the lines the share sheet shows', () {
      expect(
        _property().shareText(en, price: 'KES 20,000/mo', link: 'https://roost.example/p/1'),
        'Check out this listing on Roost:\nTest listing — KES 20,000/mo in Nairobi\nhttps://roost.example/p/1',
      );
    });

    test('is Swahili in Swahili, keeping the listing data as is', () {
      final text = _property().shareText(sw, price: 'KES 20,000/mo', link: 'https://roost.example/p/1');
      expect(text, startsWith('Angalia tangazo hili kwenye Roost:'));
      expect(text, contains('Test listing — KES 20,000/mo katika Nairobi'));
      expect(text, endsWith('https://roost.example/p/1'));
    });
  });
}
