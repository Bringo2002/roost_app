import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/services/listing_event_service.dart';
import 'package:roost_app/utils/home_feed.dart';

Property _property(int? id) => Property(
      id: id,
      title: 'Listing $id',
      description: 'A lovely place to call home.',
      location: 'Muthaiga, Nairobi',
      price: 90000,
      bedrooms: 3,
      type: 'RENTAL',
      landlordPhone: '+254712345678',
      available: true,
    );

List<int?> _ids(List<Property> list) => list.map((p) => p.id).toList();

void main() {
  group('HomeFeedMode', () {
    test('reports each tab as its own event source', () {
      expect(HomeFeedMode.forYou.eventSource, ListingEventSource.homeForYou);
      expect(HomeFeedMode.nearby.eventSource, ListingEventSource.homeNearby);
    });
  });

  group('buildHomeFeedQuery', () {
    test('nearby sends the page, size and position, and no sort', () {
      expect(
        buildHomeFeedQuery(
            mode: HomeFeedMode.nearby, page: 2, size: 20, lat: -1.28, lng: 36.82),
        'page=2&size=20&lat=-1.28&lng=36.82',
      );
    });

    test('for you adds sort=for_you', () {
      expect(
        buildHomeFeedQuery(
            mode: HomeFeedMode.forYou, page: 0, size: 20, lat: -1.28, lng: 36.82),
        'page=0&size=20&lat=-1.28&lng=36.82&sort=for_you',
      );
    });

    test('leaves the position out when it is unknown', () {
      expect(
        buildHomeFeedQuery(mode: HomeFeedMode.forYou, page: 1, size: 20),
        'page=1&size=20&sort=for_you',
      );
    });

    test('leaves the position out unless both coordinates are known', () {
      expect(
        buildHomeFeedQuery(mode: HomeFeedMode.nearby, page: 0, size: 20, lat: -1.28),
        'page=0&size=20',
      );
    });
  });

  group('mergeFeedPage', () {
    test('appends a page of new listings in order', () {
      final merged = mergeFeedPage([_property(1), _property(2)], [_property(3), _property(4)]);

      expect(_ids(merged), [1, 2, 3, 4]);
    });

    test('drops a listing an earlier page already showed, keeping the earlier one', () {
      final merged = mergeFeedPage([_property(1), _property(2)], [_property(2), _property(3)]);

      expect(_ids(merged), [1, 2, 3]);
    });

    test('drops a listing repeated within the incoming page', () {
      final merged = mergeFeedPage([_property(1)], [_property(2), _property(2)]);

      expect(_ids(merged), [1, 2]);
    });

    test('keeps listings that have no id', () {
      final merged = mergeFeedPage([_property(null)], [_property(null), _property(1)]);

      expect(_ids(merged), [null, null, 1]);
    });

    test('does not change the list it was given', () {
      final existing = [_property(1)];

      mergeFeedPage(existing, [_property(2)]);

      expect(_ids(existing), [1]);
    });
  });
}
