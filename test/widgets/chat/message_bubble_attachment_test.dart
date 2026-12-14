import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/models/message.dart';
import 'package:roost_app/models/user.dart';
import 'package:roost_app/widgets/chat/message_bubble.dart';

void main() {
  Message message({bool failed = false}) => Message(
        id: 1,
        sender: User(id: 1, name: 'Ada', email: 'ada@example.com', role: 'TENANT'),
        recipient: User(id: 2, name: 'Bo', email: 'bo@example.com', role: 'HOST'),
        content: '',
        timestamp: DateTime(2026, 12, 1, 10),
        attachmentStored: true,
      )..attachmentLoadFailed = failed;

  Future<void> show(WidgetTester tester, Message m) {
    return tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MessageBubble(
          message: m,
          isMe: false,
          onReply: () {},
          onEdit: () {},
          onDelete: () {},
          onReact: (_) {},
          onForward: () {},
        ),
      ),
    ));
  }

  testWidgets('an attachment still downloading shows a loading placeholder', (tester) async {
    await show(tester, message());

    expect(find.text('Loading attachment…'), findsOneWidget);
    expect(find.text("Couldn't load attachment"), findsNothing);
  });

  testWidgets('an attachment that failed to load says so', (tester) async {
    await show(tester, message(failed: true));

    expect(find.text("Couldn't load attachment"), findsOneWidget);
    expect(find.text('Loading attachment…'), findsNothing);
  });
}
