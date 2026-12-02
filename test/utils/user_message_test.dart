import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/utils/user_message.dart';

void main() {
  /// Runs [body] with every debugPrint captured, restoring it afterwards.
  List<String?> captureLogs(void Function() body) {
    final logs = <String?>[];
    final original = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) => logs.add(message);
    try {
      body();
    } finally {
      debugPrint = original;
    }
    return logs;
  }

  group('userMessage', () {
    test('shows an ApiException message as it is, without logging', () {
      late String message;
      final logs = captureLogs(() {
        message = userMessage(
          ApiException('No internet connection'),
          'Try again',
          source: 'Test',
        );
      });

      expect(message, 'No internet connection');
      expect(logs, isEmpty);
    });

    test('uses the fallback for any other error and logs the detail', () {
      late String message;
      final logs = captureLogs(() {
        message = userMessage(
          const FormatException('bad field'),
          'Try again',
          source: 'Test',
        );
      });

      expect(message, 'Try again');
      expect(logs, ['Test: FormatException: bad field']);
    });
  });
}
