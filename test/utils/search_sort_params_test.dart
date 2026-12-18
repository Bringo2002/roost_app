import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/utils/search_sort_params.dart';

void main() {
  group('searchSortParams', () {
    test('nearest asks for nearest-first when the position is known', () {
      expect(searchSortParams(SearchSort.nearest, lat: -1.28, lng: 36.82), {
        'lat': '-1.28',
        'lng': '36.82',
      });
    });

    test('nearest sends nothing when the position is unknown', () {
      expect(searchSortParams(SearchSort.nearest), isEmpty);
    });

    test('a half-known position is treated as unknown', () {
      expect(searchSortParams(SearchSort.nearest, lat: -1.28), isEmpty);
      expect(searchSortParams(SearchSort.nearest, lng: 36.82), isEmpty);
      expect(searchSortParams(SearchSort.priceLow, lat: -1.28), {
        'sort': 'price_asc',
      });
    });

    test('every explicit order sends its sort value and the position', () {
      const position = {'lat': '-1.28', 'lng': '36.82'};
      expect(searchSortParams(SearchSort.recommended, lat: -1.28, lng: 36.82), {
        'sort': 'recommended',
        ...position,
      });
      expect(searchSortParams(SearchSort.newest, lat: -1.28, lng: 36.82), {
        'sort': 'newest',
        ...position,
      });
      expect(searchSortParams(SearchSort.priceLow, lat: -1.28, lng: 36.82), {
        'sort': 'price_asc',
        ...position,
      });
      expect(searchSortParams(SearchSort.priceHigh, lat: -1.28, lng: 36.82), {
        'sort': 'price_desc',
        ...position,
      });
    });

    test('an explicit order with no position sends only its sort value', () {
      expect(searchSortParams(SearchSort.recommended), {'sort': 'recommended'});
      expect(searchSortParams(SearchSort.newest), {'sort': 'newest'});
      expect(searchSortParams(SearchSort.priceHigh), {'sort': 'price_desc'});
    });
  });
}
