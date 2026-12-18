import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/utils/request_key.dart';

void main() {
  test('a key is 32 lowercase hex characters', () {
    expect(newRequestKey(), matches(RegExp(r'^[0-9a-f]{32}$')));
  });

  test('keys do not repeat', () {
    final keys = {for (var i = 0; i < 1000; i++) newRequestKey()};
    expect(keys.length, 1000);
  });
}
