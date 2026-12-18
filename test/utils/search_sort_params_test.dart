import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/utils/search_sort_params.dart';

void main() {
  group('searchSortParams', () {
    test('nearest asks for nearest-first when the position is known', () {
      expect(
        searchSortParams(SearchSort.nearest, lat: -1.28, lng: 36.82),
        {'lat': '-1.28', 'lng': '36.82'},
      );
    });

    test('nearest sends nothing when the position is unknown', () {
      expect(searchSortParams(SearchSort.nearest), isEmpty);
    });

    test('a half-known position is treated as unknown', () {
      expect(searchSortParams(SearchSort.nearest, lat: -1.28), isEmpty);
      expect(searchSortParams(SearchSort.nearest, lng: 36.82), isEmpty);
    });

    test('newest omits location even when it is known', () {
      expect(
        searchSortParams(SearchSort.newest, lat: -1.28, lng: 36.82),
        isEmpty,
      );
    });

    test('recommended asks for the recommended order and omits location', () {
      expect(
        searchSortParams(SearchSort.recommended, lat: -1.28, lng: 36.82),
        {'sort': 'recommended'},
      );
    });
  });
}
