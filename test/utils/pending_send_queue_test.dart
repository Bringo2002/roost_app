import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/models/message.dart';
import 'package:roost_app/models/user.dart';
import 'package:roost_app/utils/pending_send_queue.dart';

void main() {
  Message confirmed(int id, String text) => Message(
        id: id,
        sender: User(id: 1, name: 'Ada', email: 'ada@example.com', role: 'TENANT'),
        recipient: User(id: 2, name: 'Bo', email: 'bo@example.com', role: 'HOST'),
        content: text,
        timestamp: DateTime(2026, 12, 1, 10),
      );

  group('PendingSendQueue', () {
    test('a confirmed message leaves the queue and reaches onSent', () async {
      final sent = <Message>[];
      final queue = PendingSendQueue(
        send: (p) async => confirmed(10, p.text),
        onSent: sent.add,
        errorText: (e) => 'failed',
      );

      final item = queue.add('hello');
      expect(item.status, PendingStatus.sending);
      expect(queue.items, hasLength(1));

      await pumpEventQueue();

      expect(queue.items, isEmpty);
      expect(sent.map((m) => m.content), ['hello']);
      queue.dispose();
    });

    test('a failed message stays with its text and the error', () async {
      final queue = PendingSendQueue(
        send: (p) async => throw Exception('offline'),
        onSent: (_) => fail('must not be confirmed'),
        errorText: (e) => 'no connection',
      );

      queue.add('keep me');
      await pumpEventQueue();

      expect(queue.items, hasLength(1));
      expect(queue.items.single.text, 'keep me');
      expect(queue.items.single.status, PendingStatus.failed);
      expect(queue.items.single.error, 'no connection');
      queue.dispose();
    });

    test('disposing stops the messages still waiting', () async {
      final gate = Completer<Message?>();
      final attempted = <String>[];
      final queue = PendingSendQueue(
        send: (p) {
          attempted.add(p.text);
          return gate.future;
        },
        onSent: (_) {},
        errorText: (e) => 'unused',
      );

      queue.add('one');
      queue.add('two');
      await pumpEventQueue();
      queue.dispose();
      gate.complete(null);
      await pumpEventQueue();

      expect(attempted, ['one']);
    });

    test('a null result counts as not sent', () async {
      final queue = PendingSendQueue(
        send: (p) async => null,
        onSent: (_) => fail('must not be confirmed'),
        errorText: (e) => 'unused',
      );

      queue.add('hello');
      await pumpEventQueue();

      expect(queue.items.single.status, PendingStatus.failed);
      expect(queue.items.single.error, isNotEmpty);
      queue.dispose();
    });

    test('retry delivers a failed message', () async {
      var attempts = 0;
      final sent = <Message>[];
      final queue = PendingSendQueue(
        send: (p) async {
          attempts++;
          if (attempts == 1) throw Exception('offline');
          return confirmed(11, p.text);
        },
        onSent: sent.add,
        errorText: (e) => 'no connection',
      );

      final item = queue.add('again');
      await pumpEventQueue();
      expect(item.status, PendingStatus.failed);

      queue.retry(item.localId);
      expect(item.status, PendingStatus.sending);
      expect(item.error, isNull);
      await pumpEventQueue();

      expect(queue.items, isEmpty);
      expect(sent.single.content, 'again');
      expect(attempts, 2);
      queue.dispose();
    });

    test('retry ignores a message that is still sending', () async {
      final gate = Completer<Message?>();
      var attempts = 0;
      final queue = PendingSendQueue(
        send: (p) {
          attempts++;
          return gate.future;
        },
        onSent: (_) {},
        errorText: (e) => 'x',
      );

      final item = queue.add('slow');
      await pumpEventQueue();
      queue.retry(item.localId);
      await pumpEventQueue();

      expect(attempts, 1);
      gate.complete(confirmed(12, 'slow'));
      await pumpEventQueue();
      queue.dispose();
    });

    test('discard removes a failed message but not one being sent', () async {
      final gate = Completer<Message?>();
      var first = true;
      final queue = PendingSendQueue(
        send: (p) {
          if (first) {
            first = false;
            return gate.future;
          }
          throw Exception('offline');
        },
        onSent: (_) {},
        errorText: (e) => 'x',
      );

      final sending = queue.add('one');
      final failing = queue.add('two');
      await pumpEventQueue();

      queue.discard(sending.localId);
      expect(queue.items, hasLength(2));

      gate.complete(confirmed(13, 'one'));
      await pumpEventQueue();
      expect(failing.status, PendingStatus.failed);

      queue.discard(failing.localId);
      expect(queue.items, isEmpty);
      queue.dispose();
    });

    test('messages are delivered one at a time, in order', () async {
      final started = <String>[];
      final gates = <String, Completer<Message?>>{};
      final queue = PendingSendQueue(
        send: (p) {
          started.add(p.text);
          return (gates[p.text] = Completer<Message?>()).future;
        },
        onSent: (_) {},
        errorText: (e) => 'x',
      );

      queue.add('first');
      queue.add('second');
      await pumpEventQueue();
      expect(started, ['first']);

      gates['first']!.complete(confirmed(14, 'first'));
      await pumpEventQueue();
      expect(started, ['first', 'second']);

      gates['second']!.complete(confirmed(15, 'second'));
      await pumpEventQueue();
      expect(queue.items, isEmpty);
      queue.dispose();
    });

    test('a failure does not block the messages behind it', () async {
      final sent = <String>[];
      final queue = PendingSendQueue(
        send: (p) async {
          if (p.text == 'bad') throw Exception('offline');
          return confirmed(16, p.text);
        },
        onSent: (m) => sent.add(m.content),
        errorText: (e) => 'x',
      );

      queue.add('bad');
      queue.add('good');
      await pumpEventQueue();

      expect(sent, ['good']);
      expect(queue.items.single.text, 'bad');
      queue.dispose();
    });

    test('the reply target is passed to send', () async {
      int? seen;
      final queue = PendingSendQueue(
        send: (p) async {
          seen = p.replyToMessageId;
          return confirmed(17, p.text);
        },
        onSent: (_) {},
        errorText: (e) => 'x',
      );

      queue.add('re', replyToMessageId: 42);
      await pumpEventQueue();

      expect(seen, 42);
      queue.dispose();
    });

    test('a result arriving after dispose is dropped quietly', () async {
      final gate = Completer<Message?>();
      final sent = <Message>[];
      final queue = PendingSendQueue(
        send: (p) => gate.future,
        onSent: sent.add,
        errorText: (e) => 'x',
      );

      queue.add('late');
      await pumpEventQueue();
      queue.dispose();
      gate.complete(confirmed(18, 'late'));
      await pumpEventQueue();

      expect(sent, isEmpty);
    });
  });
}
