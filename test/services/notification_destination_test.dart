import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/services/notification_destination.dart';

void main() {
  late bool handled;

  Future<void> open(WidgetTester tester, String type) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => handled = NotificationDestination.open(
              context,
              {'type': type},
              title: 'Account locked',
              body: 'Contact support.',
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('an account notice shows its message', (tester) async {
    await open(tester, 'account_locked');

    expect(handled, isTrue);
    expect(find.text('Contact support.'), findsOneWidget);
  });

  testWidgets('other notifications are left to the caller', (tester) async {
    await open(tester, 'photo_approved');

    expect(handled, isFalse);
    expect(find.byType(AlertDialog), findsNothing);
  });
}
