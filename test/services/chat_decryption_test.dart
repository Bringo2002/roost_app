import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';
import 'package:roost_app/services/chat_service.dart';
import 'package:roost_app/services/encryption_service.dart';

/// A message that cannot be decrypted right now must be tried again, and a
/// partner who has a new key must not leave the conversation unreadable.
/// Message ids are unique per test because decrypted text is cached by id for
/// the life of the app.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const email = 'ada@example.com';
  const partnerId = 2;
  const otherDevice = '🔒 Sent from another device';

  String b64url(String s) => base64Url.encode(utf8.encode(s)).replaceAll('=', '');
  final token = '${b64url('{"alg":"HS256"}')}.${b64url('{"sub":"$email"}')}.sig';

  final x25519 = X25519();
  final cipher = Chacha20.poly1305Aead();

  late SimpleKeyPair mine;
  late SimpleKeyPair partner;
  late bool partnerKeyOffline;
  late List<Map<String, dynamic>> history;
  late List<http.Request> requests;

  Future<String> publicKeyOf(SimpleKeyPair pair) async =>
      base64Encode((await pair.extractPublicKey()).bytes);

  int partnerKeyFetches() => requests
      .where((r) => r.url.path.endsWith('/api/users/$partnerId/public-key'))
      .length;

  /// A history entry encrypted by [sender] for this device.
  Future<Map<String, dynamic>> incoming(int id, String text, SimpleKeyPair sender) async {
    final secret = await x25519.sharedSecretKey(
      keyPair: sender,
      remotePublicKey: await mine.extractPublicKey(),
    );
    final box = await cipher.encrypt(utf8.encode(text), secretKey: secret);
    return {
      'id': id,
      'sender': {'id': partnerId, 'email': 'bo@example.com'},
      'recipient': {'id': 1, 'email': email},
      'content': base64Encode([...box.cipherText, ...box.mac.bytes]),
      'nonce': base64Encode(box.nonce),
      'timestamp': '2026-12-01T10:00:00',
    };
  }

  setUp(() async {
    EncryptionService.resetForTesting();
    mine = await x25519.newKeyPair();
    partner = await x25519.newKeyPair();
    final myPublic = await publicKeyOf(mine);
    FlutterSecureStorage.setMockInitialValues({
      'e2ee_private_key:$email': base64Encode(await mine.extractPrivateKeyBytes()),
      'e2ee_public_key:$email': myPublic,
    });
    AuthService.getTokenOverride = () async => token;
    partnerKeyOffline = false;
    history = [];
    requests = [];

    ApiService.client = MockClient((request) async {
      requests.add(request);
      final path = request.url.path;
      if (path.endsWith('/api/users/me')) {
        return http.Response(jsonEncode({'id': 1, 'publicKey': myPublic}), 200);
      }
      if (path.endsWith('/public-key')) {
        if (partnerKeyOffline) throw http.ClientException('offline');
        return http.Response(jsonEncode({'publicKey': await publicKeyOf(partner)}), 200);
      }
      if (path.contains('/api/chat/history/')) {
        return http.Response(jsonEncode(history), 200);
      }
      return http.Response(
        jsonEncode({
          ...jsonDecode(request.body) as Map<String, dynamic>,
          'id': 7900,
          'sender': {'id': 1, 'email': email},
          'recipient': {'id': partnerId, 'email': 'bo@example.com'},
        }),
        200,
      );
    });
  });

  tearDown(() {
    ApiService.client = http.Client();
    AuthService.getTokenOverride = null;
    EncryptionService.resetForTesting();
  });

  test('a key that cannot be fetched is not reported as another device', () async {
    final message = await incoming(7000, 'hello', partner);
    partnerKeyOffline = true;

    final text = await EncryptionService.decryptFrom(
      partnerId,
      message['content'] as String,
      message['nonce'] as String,
    );

    expect(text, "🔒 Couldn't load this message. Reopen the chat to try again.");
  });

  test('a message that failed once is decrypted on the next load', () async {
    history = [await incoming(7100, 'hello', partner)];
    partnerKeyOffline = true;
    await ChatService.getChatHistory(partnerId);

    partnerKeyOffline = false;
    final messages = await ChatService.getChatHistory(partnerId);

    expect(messages.single.content, 'hello');
  });

  test('an edited message shows its new text on the next load', () async {
    history = [await incoming(7600, 'before the edit', partner)];
    await ChatService.getChatHistory(partnerId);

    history = [await incoming(7600, 'after the edit', partner)];
    final messages = await ChatService.getChatHistory(partnerId);

    expect(messages.single.content, 'after the edit');
  });

  test('opening the chat picks up a new partner key', () async {
    history = [await incoming(7200, 'before', partner)];
    await ChatService.getChatHistory(partnerId);

    partner = await x25519.newKeyPair();
    history = [await incoming(7201, 'after', partner)];
    final messages = await ChatService.getChatHistory(partnerId);

    expect(messages.single.content, 'after');
  });

  test('a message sent after opening the chat is readable with the new partner key', () async {
    history = [await incoming(7300, 'before', partner)];
    await ChatService.getChatHistory(partnerId);
    partner = await x25519.newKeyPair();
    await ChatService.getChatHistory(partnerId);

    await ChatService.sendMessage(partnerId, 'reply');

    final sent = jsonDecode(requests.last.body) as Map<String, dynamic>;
    final combined = base64Decode(sent['content'] as String);
    final secret = await x25519.sharedSecretKey(
      keyPair: partner,
      remotePublicKey: await mine.extractPublicKey(),
    );
    final plain = await cipher.decrypt(
      SecretBox(
        combined.sublist(0, combined.length - 16),
        nonce: base64Decode(sent['nonce'] as String),
        mac: Mac(combined.sublist(combined.length - 16)),
      ),
      secretKey: secret,
    );
    expect(utf8.decode(plain), 'reply');
  });

  test('a new partner key is picked up while the chat stays open', () async {
    EncryptionService.keyRecheckInterval = Duration.zero;
    history = [await incoming(7400, 'before', partner)];
    await ChatService.getChatHistory(partnerId);

    partner = await x25519.newKeyPair();
    history = [await incoming(7401, 'after', partner)];
    final messages = await ChatService.getChatHistory(partnerId, afterId: 7400);

    expect(messages.single.content, 'after');
  });

  test('unreadable messages do not ask for the partner key once each', () async {
    final stranger = await x25519.newKeyPair();
    history = [
      await incoming(7500, 'one', stranger),
      await incoming(7501, 'two', stranger),
      await incoming(7502, 'three', stranger),
    ];

    final messages = await ChatService.getChatHistory(partnerId);

    expect(messages.map((m) => m.content), everyElement(otherDevice));
    expect(partnerKeyFetches(), 1);
  });
}
