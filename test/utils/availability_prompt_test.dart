import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/utils/availability_prompt.dart';

void main() {
  test('reads the listing from both availability notifications', () {
    for (final type in ['availability_check', 'availability_expired']) {
      expect(
        AvailabilityPrompt.propertyIdFrom({'type': type, 'propertyId': '7'}),
        7,
      );
    }
  });

  test('ignores other notifications and unusable ids', () {
    expect(AvailabilityPrompt.propertyIdFrom(null), isNull);
    expect(
      AvailabilityPrompt.propertyIdFrom({'type': 'chat', 'propertyId': '7'}),
      isNull,
    );
    expect(
      AvailabilityPrompt.propertyIdFrom({'type': 'availability_check'}),
      isNull,
    );
  });
}
