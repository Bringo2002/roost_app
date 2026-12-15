import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/models/my_listings_page.dart';

/// One PropertyListItemDto exactly as Roost serializes it (field names
/// from PropertyListItemDto.java).
Map<String, dynamic> _row() => {
      'id': 7,
      'title': 'Cozy Bedsitter',
      'location': 'Kilimani, Nairobi',
      'price': 25000.0,
      'bedrooms': 1,
      'type': 'RENTAL',
      'available': true,
      'imageUrl': 'https://cdn.example/p.jpg',
      'verified': false,
      'gpsVerified': true,
      'status': 'PUBLISHED',
      'listedAt': '2026-03-14T10:15:30.123456',
      'landlordEndorsed': true,
      'endorsementToken': 'tok-123',
      'ownerVerifyName': 'Jane Owner',
      'ownerVerifyPhone': '+254711000000',
      'managerRole': 'CARETAKER',
    };

const _requiredKeys = [
  'id',
  'price',
  'bedrooms',
  'available',
  'verified',
  'gpsVerified',
  'status',
  'landlordEndorsed',
  'managerRole',
];

const _nullableKeys = [
  'title',
  'location',
  'type',
  'imageUrl',
  'listedAt',
  'endorsementToken',
  'ownerVerifyName',
  'ownerVerifyPhone',
];

Matcher _formatError(String fragment) => throwsA(
      isA<FormatException>()
          .having((e) => e.message, 'message', contains(fragment)),
    );

void main() {
  group('PropertyListItem.fromJson', () {
    test('parses a row exactly as the backend serializes it', () {
      final item = PropertyListItem.fromJson(_row());

      expect(item.id, 7);
      expect(item.title, 'Cozy Bedsitter');
      expect(item.location, 'Kilimani, Nairobi');
      expect(item.price, 25000.0);
      expect(item.bedrooms, 1);
      expect(item.type, 'RENTAL');
      expect(item.available, isTrue);
      expect(item.imageUrl, 'https://cdn.example/p.jpg');
      expect(item.verified, isFalse);
      expect(item.gpsVerified, isTrue);
      expect(item.status, 'PUBLISHED');
      expect(item.listedAt, DateTime(2026, 3, 14, 10, 15, 30, 123, 456));
      expect(item.landlordEndorsed, isTrue);
      expect(item.endorsementToken, 'tok-123');
      expect(item.ownerVerifyName, 'Jane Owner');
      expect(item.ownerVerifyPhone, '+254711000000');
      expect(item.managerRole, 'CARETAKER');
    });

    test('accepts a whole-number price sent as an int', () {
      final json = _row()..['price'] = 25000;

      expect(PropertyListItem.fromJson(json).price, 25000.0);
    });

    test('accepts null for every nullable field, as a bare draft has', () {
      final json = _row();
      for (final key in _nullableKeys) {
        json[key] = null;
      }

      final item = PropertyListItem.fromJson(json);

      expect(item.title, isNull);
      expect(item.location, isNull);
      expect(item.type, isNull);
      expect(item.imageUrl, isNull);
      expect(item.listedAt, isNull);
      expect(item.endorsementToken, isNull);
      expect(item.ownerVerifyName, isNull);
      expect(item.ownerVerifyPhone, isNull);
    });

    for (final key in [..._requiredKeys, ..._nullableKeys]) {
      test("throws, naming the field, when '$key' is missing", () {
        final json = _row()..remove(key);

        expect(
          () => PropertyListItem.fromJson(json),
          _formatError("'item.$key'"),
        );
      });
    }

    for (final key in _requiredKeys) {
      test("throws when '$key' is null", () {
        final json = _row()..[key] = null;

        expect(
          () => PropertyListItem.fromJson(json),
          _formatError("'item.$key'"),
        );
      });
    }

    test('throws when a bool is sent as a string', () {
      final json = _row()..['available'] = 'true';

      expect(
        () => PropertyListItem.fromJson(json),
        _formatError("'item.available'"),
      );
    });

    test('throws when the price is a string', () {
      final json = _row()..['price'] = '25000';

      expect(
        () => PropertyListItem.fromJson(json),
        _formatError("'item.price'"),
      );
    });

    test('throws when listedAt is not a date-time', () {
      final json = _row()..['listedAt'] = 'not-a-date';

      expect(
        () => PropertyListItem.fromJson(json),
        _formatError("'item.listedAt'"),
      );
    });

    test('names the row in the message when given where', () {
      final json = _row()..remove('price');

      expect(
        () => PropertyListItem.fromJson(json, where: 'items[3]'),
        _formatError("'items[3].price'"),
      );
    });
  });

  group('PropertyListItem', () {
    test('copyWith changes only the fields it is given', () {
      final item = PropertyListItem.fromJson(_row());

      final copy = item.copyWith(available: false, status: 'RENTED');

      expect(copy.available, isFalse);
      expect(copy.status, 'RENTED');
      expect(copy.verified, item.verified);
      expect(copy.gpsVerified, item.gpsVerified);
      expect(copy.title, item.title);
      expect(copy.id, item.id);
    });

    test('isDirectLandlord is true only for the LANDLORD role', () {
      final landlord =
          PropertyListItem.fromJson(_row()..['managerRole'] = 'LANDLORD');
      final caretaker = PropertyListItem.fromJson(_row());

      expect(landlord.isDirectLandlord, isTrue);
      expect(caretaker.isDirectLandlord, isFalse);
    });
  });
}
