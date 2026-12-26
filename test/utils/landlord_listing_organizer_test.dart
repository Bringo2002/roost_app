import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/models/my_listings_page.dart';
import 'package:roost_app/utils/landlord_listing_organizer.dart';

PropertyListItem _property({
  int id = 1,
  String status = 'PUBLISHED',
  bool available = true,
}) {
  return PropertyListItem(
    id: id,
    title: 'Listing $id',
    location: 'Nairobi',
    price: 10000,
    bedrooms: 1,
    type: 'RENTAL',
    available: available,
    imageUrl: null,
    verified: false,
    gpsVerified: false,
    status: status,
    listedAt: null,
    landlordEndorsed: false,
    endorsementToken: null,
    ownerVerifyName: null,
    ownerVerifyPhone: null,
    managerRole: 'LANDLORD',
  );
}

void main() {
  group('LandlordListingOrganizer.sortDraftsFirst', () {
    test('moves all DRAFT listings ahead of everything else', () {
      final listings = [
        _property(id: 1, status: 'PUBLISHED'),
        _property(id: 2, status: 'DRAFT'),
        _property(id: 3, status: 'PUBLISHED'),
        _property(id: 4, status: 'DRAFT'),
      ];

      final sorted = LandlordListingOrganizer.sortDraftsFirst(listings);

      expect(sorted.take(2).map((p) => p.status), everyElement('DRAFT'));
      expect(sorted.skip(2).map((p) => p.status), everyElement('PUBLISHED'));
    });

    test('is a no-op when there are no drafts', () {
      final listings = [
        _property(id: 1, status: 'PUBLISHED'),
        _property(id: 2, status: 'PUBLISHED'),
      ];

      final sorted = LandlordListingOrganizer.sortDraftsFirst(listings);

      expect(sorted.map((p) => p.id), [1, 2]);
    });

    test('sorts in place and returns the same list instance', () {
      final listings = [
        _property(id: 1, status: 'PUBLISHED'),
        _property(id: 2, status: 'DRAFT'),
      ];

      final result = LandlordListingOrganizer.sortDraftsFirst(listings);

      expect(identical(result, listings), isTrue);
    });
  });

  group('LandlordListingOrganizer.applyFilter', () {
    final listings = [
      _property(id: 1, status: 'PUBLISHED', available: true),
      _property(id: 2, status: 'DRAFT', available: true),
      _property(id: 3, status: 'PUBLISHED', available: false),
      _property(id: 4, status: 'DRAFT', available: false),
    ];

    test('ALL returns every listing unchanged', () {
      final result = LandlordListingOrganizer.applyFilter(
          listings, LandlordListingOrganizer.filterAll);
      expect(result.map((p) => p.id), [1, 2, 3, 4]);
    });

    test('PUBLISHED returns only published AND available listings', () {
      final result = LandlordListingOrganizer.applyFilter(
          listings, LandlordListingOrganizer.filterPublished);
      expect(result.map((p) => p.id), [1]);
    });

    test('DRAFT returns only draft listings regardless of availability', () {
      final result = LandlordListingOrganizer.applyFilter(
          listings, LandlordListingOrganizer.filterDraft);
      expect(result.map((p) => p.id), [2, 4]);
    });

    test('RENTED returns only unavailable listings regardless of status', () {
      final result = LandlordListingOrganizer.applyFilter(
          listings, LandlordListingOrganizer.filterRented);
      expect(result.map((p) => p.id), [3, 4]);
    });

    test('an unrecognized filter value falls back to the full list', () {
      final result =
          LandlordListingOrganizer.applyFilter(listings, 'SOMETHING_ELSE');
      expect(result.map((p) => p.id), [1, 2, 3, 4]);
    });
  });

  group('LandlordListingOrganizer.matches', () {
    test('ALL matches every property regardless of status/availability', () {
      expect(
          LandlordListingOrganizer.matches(
              _property(status: 'DRAFT', available: false), 'ALL'),
          isTrue);
      expect(
          LandlordListingOrganizer.matches(
              _property(status: 'PUBLISHED', available: true), 'ALL'),
          isTrue);
    });

    test('PUBLISHED requires status PUBLISHED and available true', () {
      final published = _property(status: 'PUBLISHED', available: true);
      final publishedButRented =
          _property(status: 'PUBLISHED', available: false);
      final draft = _property(status: 'DRAFT', available: true);

      expect(LandlordListingOrganizer.matches(published, 'PUBLISHED'), isTrue);
      expect(LandlordListingOrganizer.matches(publishedButRented, 'PUBLISHED'),
          isFalse);
      expect(LandlordListingOrganizer.matches(draft, 'PUBLISHED'), isFalse);
    });

    test('DRAFT only checks status, ignores availability', () {
      expect(
          LandlordListingOrganizer.matches(
              _property(status: 'DRAFT', available: true), 'DRAFT'),
          isTrue);
      expect(
          LandlordListingOrganizer.matches(
              _property(status: 'DRAFT', available: false), 'DRAFT'),
          isTrue);
      expect(
          LandlordListingOrganizer.matches(
              _property(status: 'PUBLISHED', available: true), 'DRAFT'),
          isFalse);
    });

    test('RENTED only checks availability, ignores status', () {
      expect(
          LandlordListingOrganizer.matches(
              _property(status: 'PUBLISHED', available: false), 'RENTED'),
          isTrue);
      expect(
          LandlordListingOrganizer.matches(
              _property(status: 'DRAFT', available: false), 'RENTED'),
          isTrue);
      expect(
          LandlordListingOrganizer.matches(
              _property(status: 'PUBLISHED', available: true), 'RENTED'),
          isFalse);
    });

    test('an unrecognized filter matches everything, same as ALL', () {
      expect(
          LandlordListingOrganizer.matches(
              _property(status: 'DRAFT', available: false), 'BOGUS'),
          isTrue);
    });
  });
}
