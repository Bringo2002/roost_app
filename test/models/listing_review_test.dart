import 'package:flutter_test/flutter_test.dart';

import 'package:roost_app/models/listing_review.dart';

ListingReview _review({
  int photoCount = 3,
  int minPhotos = 3,
  String title = 'Cozy Bedsitter',
  String houseTypeLabel = '1 Bed',
  double price = 25000,
  String priceLabel = 'KES 25,000/mo',
  int bedrooms = 1,
  int bathrooms = 1,
  String location = 'Kilimani, Nairobi',
  bool locationConfirmed = true,
  bool gpsVerified = false,
  List<String> amenities = const [],
  String phone = '+254712345678',
  String managementSummary = 'Direct Owner',
}) {
  return ListingReview(
    photoCount: photoCount,
    minPhotos: minPhotos,
    title: title,
    houseTypeLabel: houseTypeLabel,
    price: price,
    priceLabel: priceLabel,
    bedrooms: bedrooms,
    bathrooms: bathrooms,
    location: location,
    locationConfirmed: locationConfirmed,
    gpsVerified: gpsVerified,
    amenities: amenities,
    phone: phone,
    managementSummary: managementSummary,
  );
}

ReviewItem _item(ListingReview review, ReviewSection section) =>
    review.items.singleWhere((item) => item.section == section);

void main() {
  group('ListingReview items', () {
    test('lists the six sections in wizard order', () {
      expect(_review().items.map((i) => i.section), [
        ReviewSection.photos,
        ReviewSection.basics,
        ReviewSection.location,
        ReviewSection.amenities,
        ReviewSection.contact,
        ReviewSection.management,
      ]);
    });

    test('titles each section', () {
      expect(_review().items.map((i) => i.title), [
        'Photos',
        'Basics',
        'Location',
        'Amenities',
        'Contact',
        'Management',
      ]);
    });

    test('sends each Edit link to its wizard step', () {
      final steps = {
        for (final item in _review().items) item.section: item.section.editStep,
      };

      expect(steps, {
        ReviewSection.photos: 0,
        ReviewSection.basics: 1,
        ReviewSection.location: 2,
        ReviewSection.amenities: 3,
        ReviewSection.contact: 4,
        ReviewSection.management: 4,
      });
    });
  });

  group('photos', () {
    test('pluralizes the count', () {
      expect(
        _item(_review(photoCount: 1), ReviewSection.photos).value,
        '1 photo added',
      );
      expect(
        _item(_review(photoCount: 4), ReviewSection.photos).value,
        '4 photos added',
      );
      expect(
        _item(_review(photoCount: 0), ReviewSection.photos).value,
        '0 photos added',
      );
    });

    test('is ok from the minimum count up', () {
      expect(_item(_review(photoCount: 2), ReviewSection.photos).isOk, isFalse);
      expect(_item(_review(photoCount: 3), ReviewSection.photos).isOk, isTrue);
      expect(_item(_review(photoCount: 9), ReviewSection.photos).isOk, isTrue);
    });
  });

  group('basics', () {
    test('summarizes type, price and rooms', () {
      expect(
        _item(_review(bedrooms: 2, bathrooms: 1), ReviewSection.basics).value,
        '1 Bed · KES 25,000/mo\n2 bed · 1 bath',
      );
    });

    test('is ok with a title and a positive price', () {
      expect(_item(_review(), ReviewSection.basics).isOk, isTrue);
    });

    test('is not ok without a title', () {
      expect(_item(_review(title: '   '), ReviewSection.basics).isOk, isFalse);
    });

    test('is not ok with a zero price', () {
      expect(_item(_review(price: 0), ReviewSection.basics).isOk, isFalse);
    });
  });

  group('location', () {
    test('shows the trimmed location', () {
      expect(
        _item(_review(location: '  Roysambu  '), ReviewSection.location).value,
        'Roysambu',
      );
    });

    test('says not set when empty', () {
      final item = _item(_review(location: ' '), ReviewSection.location);

      expect(item.value, '(not set)');
      expect(item.isOk, isFalse);
    });

    test('needs the location confirmed to be ok', () {
      expect(
        _item(_review(locationConfirmed: false), ReviewSection.location).isOk,
        isFalse,
      );
      expect(_item(_review(), ReviewSection.location).isOk, isTrue);
    });

    test('shows a GPS badge only when verified', () {
      expect(
        _item(_review(gpsVerified: true), ReviewSection.location).badge,
        'GPS verified',
      );
      expect(_item(_review(), ReviewSection.location).badge, isNull);
    });
  });

  group('amenities', () {
    test('says none selected when empty', () {
      expect(_item(_review(), ReviewSection.amenities).value, 'None selected');
    });

    test('joins the selected amenities', () {
      expect(
        _item(
          _review(amenities: ['WiFi / Fiber', 'Parking', 'Sauna']),
          ReviewSection.amenities,
        ).value,
        'WiFi / Fiber · Parking · Sauna',
      );
    });

    test('is always ok, since amenities are optional', () {
      expect(_item(_review(), ReviewSection.amenities).isOk, isTrue);
    });
  });

  group('contact', () {
    test('shows the trimmed phone number', () {
      expect(
        _item(_review(phone: ' 0712345678 '), ReviewSection.contact).value,
        '0712345678',
      );
    });

    test('says no phone and is not ok when empty', () {
      final item = _item(_review(phone: ''), ReviewSection.contact);

      expect(item.value, '(no phone)');
      expect(item.isOk, isFalse);
    });
  });

  group('management', () {
    test('shows the management summary and is always ok', () {
      final item = _item(
        _review(managementSummary: 'Caretaker: Joyce'),
        ReviewSection.management,
      );

      expect(item.value, 'Caretaker: Joyce');
      expect(item.isOk, isTrue);
    });
  });

  group('ListingReview.managementSummary', () {
    String summary({
      String managerRole = 'LANDLORD',
      String caretakerName = '',
      bool caretakerLivesOnSite = false,
      String ownerName = '',
      bool noViewingFeePledge = false,
    }) {
      return ListingReview.managementSummary(
        managerRole: managerRole,
        caretakerName: caretakerName,
        caretakerLivesOnSite: caretakerLivesOnSite,
        ownerName: ownerName,
        noViewingFeePledge: noViewingFeePledge,
      );
    }

    test('is Direct Owner for a landlord, ignoring the other fields', () {
      expect(
        summary(
          caretakerName: 'Joyce',
          caretakerLivesOnSite: true,
          ownerName: 'Mr Kamau',
          noViewingFeePledge: true,
        ),
        'Direct Owner',
      );
    });

    test('names a caretaker', () {
      expect(
        summary(managerRole: 'CARETAKER', caretakerName: 'Joyce'),
        'Caretaker: Joyce',
      );
    });

    test('names an agent', () {
      expect(
        summary(managerRole: 'AGENT', caretakerName: 'Peter'),
        'Agent: Peter',
      );
    });

    test('adds lives on-site for a caretaker only', () {
      expect(
        summary(
          managerRole: 'CARETAKER',
          caretakerName: 'Joyce',
          caretakerLivesOnSite: true,
        ),
        'Caretaker: Joyce | Lives on-site',
      );
      expect(
        summary(
          managerRole: 'AGENT',
          caretakerName: 'Peter',
          caretakerLivesOnSite: true,
        ),
        'Agent: Peter',
      );
    });

    test('adds the pending owner and trims their name', () {
      expect(
        summary(
          managerRole: 'AGENT',
          caretakerName: 'Peter',
          ownerName: '  Mr Kamau ',
        ),
        'Agent: Peter | Owner: Mr Kamau (pending endorsement)',
      );
    });

    test('adds the free viewings pledge', () {
      expect(
        summary(
          managerRole: 'CARETAKER',
          caretakerName: 'Joyce',
          noViewingFeePledge: true,
        ),
        'Caretaker: Joyce | Free viewings pledged',
      );
    });

    test('combines every part in order', () {
      expect(
        summary(
          managerRole: 'CARETAKER',
          caretakerName: 'Joyce',
          caretakerLivesOnSite: true,
          ownerName: 'Mr Kamau',
          noViewingFeePledge: true,
        ),
        'Caretaker: Joyce | Lives on-site | '
        'Owner: Mr Kamau (pending endorsement) | Free viewings pledged',
      );
    });
  });
}
