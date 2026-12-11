import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/models/country_config.dart';
import 'package:roost_app/services/country_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // CountryService is a singleton and setCountry() also saves to
  // SharedPreferences, so mock that and put Kenya back afterwards.
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(() => CountryService.instance.setCountry(CountryConfig.kenya));
  });

  Future<CountryService> using(CountryConfig country) async {
    await CountryService.instance.setCountry(country);
    return CountryService.instance;
  }

  group('CountryService price formatting', () {
    test('Kenya groups in thousands with a spaced currency code', () async {
      final service = await using(CountryConfig.kenya);

      expect(service.formatPrice(1250000), 'KES 1,250,000');
      expect(service.formatNumber(25000), '25,000');
    });

    test('India groups in lakhs and crores', () async {
      final service = await using(CountryConfig.india);

      expect(service.formatPrice(1250000), '₹12,50,000');
      expect(service.formatPrice(25000), '₹25,000');
      expect(service.formatNumber(12345678), '1,23,45,678');
    });

    test('the United States keeps its dollar sign with no gap', () async {
      final service = await using(CountryConfig.unitedStates);

      expect(service.formatPrice(2500), r'$2,500');
    });

    test('prices are rounded to whole units', () async {
      final service = await using(CountryConfig.kenya);

      expect(service.formatPrice(25000.4), 'KES 25,000');
    });

    test('a per-month price adds the period', () async {
      final service = await using(CountryConfig.kenya);

      expect(service.formatPriceWithPeriod(25000), 'KES 25,000/mo');
    });
  });
}
