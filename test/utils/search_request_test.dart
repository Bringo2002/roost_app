import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/utils/search_request.dart';

void main() {
  group('normalizeSearchText', () {
    test('trims, lowercases and collapses spaces', () {
      expect(normalizeSearchText('  Kilimani   Nairobi '), 'kilimani nairobi');
    });

    test('the same words normalize the same', () {
      expect(normalizeSearchText('KILIMANI'), normalizeSearchText('kilimani '));
    });

    test('blank text is empty', () {
      expect(normalizeSearchText('   '), '');
    });
  });

  group('searchFilterParams', () {
    test('a place name goes to q untouched', () {
      expect(searchFilterParams('Kilimani'), {'q': 'kilimani'});
    });

    test('a typed city stays in q', () {
      expect(searchFilterParams('Mombasa'), {'q': 'mombasa'});
      expect(searchFilterParams('Sunrise Court Nairobi'), {'q': 'sunrise court nairobi'});
    });

    test('filler words are not sent', () {
      expect(searchFilterParams('house for rent in Kilimani'), {'q': 'kilimani'});
    });

    test('blank text sends nothing', () {
      expect(searchFilterParams('   '), isEmpty);
    });

    test('price and house type typed in the text become typed parameters', () {
      final p = searchFilterParams('studio under 20k');
      expect(p['type'], 'STUDIO');
      expect(p['maxPrice'], '20000.0');
      expect(p.containsKey('q'), isFalse);
    });

    test('place words and a typed price together', () {
      final p = searchFilterParams('bedsitter Kilimani under 15000');
      expect(p['type'], 'BEDSITTER');
      expect(p['maxPrice'], '15000.0');
      expect(p['q'], 'kilimani');
    });

    test('3BR+ is a bedrooms floor, never a type', () {
      final fromSheet = searchFilterParams('', houseType: '3BR+');
      expect(fromSheet, {'bedrooms': '3'});
      final fromSheetWithMore = searchFilterParams('', houseType: '3BR+', bedrooms: 4);
      expect(fromSheetWithMore, {'bedrooms': '4'});
    });

    test('the sheet keeps its house type when the text names another', () {
      final p = searchFilterParams('studio', houseType: '2BR');
      expect(p['type'], '2BR');
    });

    test('a price typed in the text tightens the sheet range', () {
      final p = searchFilterParams('under 20k', minPrice: 10000, maxPrice: 50000);
      expect(p['minPrice'], '10000.0');
      expect(p['maxPrice'], '20000.0');
      final wider = searchFilterParams('under 80k', minPrice: 10000, maxPrice: 50000);
      expect(wider['maxPrice'], '50000.0');
    });

    test('furnished from either the sheet or the text', () {
      expect(searchFilterParams('furnished studio')['furnished'], 'true');
      expect(searchFilterParams('Kilimani', furnished: true)['furnished'], 'true');
      expect(searchFilterParams('Kilimani').containsKey('furnished'), isFalse);
    });

    test('server amenities become typed parameters, others stay local', () {
      final p = searchFilterParams('Kilimani parking wifi pool');
      expect(p['parking'], 'true');
      expect(p['wifi'], 'true');
      expect(p.containsKey('pool'), isFalse);
      expect(p['q'], 'kilimani');
    });

    test('letters outside a-z are kept in q', () {
      expect(searchFilterParams('São Paulo'), {'q': 'são paulo'});
    });

    test('sheet bedrooms are sent with a type', () {
      final p = searchFilterParams('Kilimani', houseType: '2BR', bedrooms: 2);
      expect(p, {'type': '2BR', 'bedrooms': '2', 'q': 'kilimani'});
    });
  });
}
