import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/utils/pending_send_queue.dart';
import 'package:roost_app/widgets/chat/pending_message_bubble.dart';

void main() {
  Future<void> show(
    WidgetTester tester,
    PendingMessage message, {
    VoidCallback? onRetry,
    VoidCallback? onDiscard,
  }) {
    return tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: PendingMessageBubble(
          message: message,
          onRetry: onRetry ?? () {},
          onDiscard: onDiscard ?? () {},
        ),
      ),
    ));
  }

  testWidgets('shows the text and Sending while in flight', (tester) async {
    await show(tester, PendingMessage(localId: 1, text: 'hello'));

    expect(find.text('hello'), findsOneWidget);
    expect(find.text('Sending…'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    expect(find.text('Delete'), findsNothing);

    // Replace the spinner so no animation outlives the test.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a failed message shows the reason, Retry and Delete', (tester) async {
    var retried = 0;
    var discarded = 0;
    final message = PendingMessage(localId: 1, text: 'hello')
      ..status = PendingStatus.failed
      ..error = 'No connection';

    await show(tester, message,
        onRetry: () => retried++, onDiscard: () => discarded++);

    expect(find.text('hello'), findsOneWidget);
    expect(find.text('No connection'), findsOneWidget);
    expect(find.text('Sending…'), findsNothing);

    await tester.tap(find.text('Retry'));
    await tester.tap(find.text('Delete'));
    expect(retried, 1);
    expect(discarded, 1);
  });
}
