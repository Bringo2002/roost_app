import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/models/message.dart';
import 'package:roost_app/models/user.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';
import 'package:roost_app/services/chat_service.dart';

/// Chat history no longer carries attachment bytes; [ChatService.loadAttachments]
/// fetches them afterwards. Message ids are unique per test because decrypted
/// attachments are cached by id for the life of the app.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final plain = Uint8List.fromList([1, 2, 3, 4]);

  Message message(int id, {bool stored = true}) => Message(
        id: id,
        sender: User(id: 2, name: 'Bo', email: 'bo@example.com', role: 'HOST'),
        recipient: User(id: 1, name: 'Ada', email: 'ada@example.com', role: 'TENANT'),
        content: '',
        timestamp: DateTime(2026, 12, 1, 10),
        attachmentNonce: 'nonce',
        attachmentStored: stored,
      )..attachmentFileName = 'photo.jpg';

  setUp(() {
    AuthService.getTokenOverride = () async => 'test-token';
    ChatService.decryptBytesOverride = (partnerId, content, nonce) async => plain;
  });

  tearDown(() {
    ApiService.client = http.Client();
    AuthService.getTokenOverride = null;
    AuthService.refreshTokenOverride = null;
    ChatService.decryptBytesOverride = null;
  });

  test('fetches the attachment from its own endpoint and decrypts it in place', () async {
    final requests = <http.Request>[];
    ApiService.client = MockClient((request) async {
      requests.add(request);
      return http.Response.bytes([9, 9, 9], 200);
    });
    final m = message(9001);

    await ChatService.loadAttachments([m], 2);

    expect(requests.single.url.path, '/api/chat/9001/attachment');
    expect(m.attachmentBytes, plain);
    expect(m.attachmentLoadFailed, isFalse);
  });

  test('a second message object for the same id is filled from the cache, not the network', () async {
    var calls = 0;
    ApiService.client = MockClient((_) async {
      calls++;
      return http.Response.bytes([9], 200);
    });

    await ChatService.loadAttachments([message(9002)], 2);
    final again = message(9002);
    await ChatService.loadAttachments([again], 2);

    expect(calls, 1);
    expect(again.attachmentBytes, plain);
  });

  test('an unavailable attachment is marked failed and keeps no bytes', () async {
    ApiService.client = MockClient((_) async => http.Response('', 404));
    final m = message(9003);

    await ChatService.loadAttachments([m], 2);

    expect(m.attachmentBytes, isNull);
    expect(m.attachmentLoadFailed, isTrue);
  });

  test('bytes that cannot be decrypted are marked failed', () async {
    ApiService.client = MockClient((_) async => http.Response.bytes([9], 200));
    ChatService.decryptBytesOverride = (partnerId, content, nonce) async => null;
    final m = message(9004);

    await ChatService.loadAttachments([m], 2);

    expect(m.attachmentBytes, isNull);
    expect(m.attachmentLoadFailed, isTrue);
  });

  test('messages without an attachment, or already loaded, are left alone', () async {
    var calls = 0;
    ApiService.client = MockClient((_) async {
      calls++;
      return http.Response.bytes([9], 200);
    });
    final noAttachment = message(9005, stored: false);
    final loaded = message(9006)..attachmentBytes = plain;

    await ChatService.loadAttachments([noAttachment, loaded], 2);

    expect(calls, 0);
  });

  test('reports progress after each attachment', () async {
    ApiService.client = MockClient((_) async => http.Response.bytes([9], 200));
    var changes = 0;

    await ChatService.loadAttachments(
      [message(9007), message(9008)],
      2,
      onChanged: () => changes++,
    );

    expect(changes, 2);
  });

  test('loads newest first and at most three at a time', () async {
    final started = <int>[];
    final gates = <int, Completer<http.Response>>{};
    ApiService.client = MockClient((request) {
      final id = int.parse(request.url.pathSegments[2]);
      started.add(id);
      return (gates[id] = Completer<http.Response>()).future;
    });
    final messages = [for (var id = 9101; id <= 9105; id++) message(id)];

    final done = ChatService.loadAttachments(messages, 2);
    await pumpEventQueue();

    expect(started, [9105, 9104, 9103]);

    gates[9105]!.complete(http.Response.bytes([9], 200));
    await pumpEventQueue();
    expect(started, [9105, 9104, 9103, 9102]);

    for (final id in [9104, 9103, 9102]) {
      gates[id]!.complete(http.Response.bytes([9], 200));
    }
    await pumpEventQueue();
    gates[9101]!.complete(http.Response.bytes([9], 200));
    await done;

    expect(messages.every((m) => m.attachmentBytes != null), isTrue);
  });

  test('two callers asking for the same attachment share one request', () async {
    var calls = 0;
    final gate = Completer<http.Response>();
    ApiService.client = MockClient((_) {
      calls++;
      return gate.future;
    });
    final first = message(9201);
    final second = message(9201);

    final a = ChatService.loadAttachments([first], 2);
    final b = ChatService.loadAttachments([second], 2);
    await pumpEventQueue();
    gate.complete(http.Response.bytes([9], 200));
    await Future.wait([a, b]);

    expect(calls, 1);
    expect(first.attachmentBytes, plain);
    expect(second.attachmentBytes, plain);
  });
}
