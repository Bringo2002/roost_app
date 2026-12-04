import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/models/message.dart';
import 'package:roost_app/models/user.dart';
import 'package:roost_app/widgets/chat/message_bubble.dart';

void main() {
  Message message() => Message(
        id: 1,
        sender: User(id: 1, name: 'Ada', email: 'ada@example.com', role: 'TENANT'),
        recipient: User(id: 2, name: 'Bo', email: 'bo@example.com', role: 'HOST'),
        content: 'hello there',
        timestamp: DateTime(2026, 12, 1, 10),
      );

  Future<void> openMenu(WidgetTester tester, {required bool isMe, VoidCallback? onDelete}) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MessageBubble(
          message: message(),
          isMe: isMe,
          onReply: () {},
          onEdit: () {},
          onDelete: onDelete ?? () {},
          onReact: (_) {},
          onForward: () {},
        ),
      ),
    ));
    await tester.longPress(find.text('hello there'));
    await tester.pumpAndSettle();
  }

  testWidgets('offers Delete on your own message', (tester) async {
    var deleted = 0;
    await openMenu(tester, isMe: true, onDelete: () => deleted++);

    expect(find.text('Delete'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(deleted, 1);
  });

  testWidgets('does not offer Delete on a message you received', (tester) async {
    await openMenu(tester, isMe: false);

    expect(find.text('Copy Text'), findsOneWidget);
    expect(find.text('Delete'), findsNothing);
  });
}
