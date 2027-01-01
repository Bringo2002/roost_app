import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';
import 'package:roost_app/services/encryption_service.dart';

/// The chat key must reach the server without the user opening a chat, so
/// anyone can be messaged. HTTP goes through [ApiService.client], auth
/// through [AuthService.getTokenOverride], and the on-device keys through
/// the secure-storage mock.
void main() {
  const email = 'ada@example.com';

  String b64url(String s) => base64Url.encode(utf8.encode(s)).replaceAll('=', '');
  final token = '${b64url('{"alg":"HS256"}')}.${b64url('{"sub":"$email"}')}.sig';

  setUp(() {
    EncryptionService.resetForTesting();
    FlutterSecureStorage.setMockInitialValues({});
    AuthService.getTokenOverride = () async => token;
  });

  tearDown(() {
    ApiService.client = http.Client();
    AuthService.getTokenOverride = null;
    AuthService.refreshTokenOverride = null;
    EncryptionService.resetForTesting();
  });

  /// Seeds the device with a keypair and returns its public key (base64).
  Future<String> storeKeypairOnDevice() async {
    final pair = await X25519().newKeyPair();
    final priv = base64Encode(await pair.extractPrivateKeyBytes());
    final pub = base64Encode((await pair.extractPublicKey()).bytes);
    FlutterSecureStorage.setMockInitialValues({
      'e2ee_private_key:$email': priv,
      'e2ee_public_key:$email': pub,
    });
    return pub;
  }

  /// Answers GET /api/users/me with [serverKey] and records every request.
  List<http.Request> serverHoldsKey(String? serverKey) {
    final requests = <http.Request>[];
    ApiService.client = MockClient((request) async {
      requests.add(request);
      if (request.method == 'GET') {
        return http.Response(jsonEncode({'id': 1, 'publicKey': serverKey}), 200);
      }
      return http.Response('{"status":"ok"}', 200);
    });
    return requests;
  }

  test('a brand-new device uploads its key', () async {
    final requests = serverHoldsKey(null);

    await EncryptionService.ensureInitialized();

    final puts = requests.where((r) => r.method == 'PUT').toList();
    expect(puts, hasLength(1));
    expect(puts.single.url.path, endsWith('/api/users/public-key'));
    expect(jsonDecode(puts.single.body)['publicKey'], isNotEmpty);
  });

  test('a device that already has keys fills in a key the server is missing', () async {
    final stored = await storeKeypairOnDevice();
    final requests = serverHoldsKey(null);

    await EncryptionService.ensureInitialized();

    final puts = requests.where((r) => r.method == 'PUT').toList();
    expect(puts, hasLength(1));
    expect(jsonDecode(puts.single.body)['publicKey'], stored);
  });

  test('an empty key on the server counts as missing', () async {
    final stored = await storeKeypairOnDevice();
    final requests = serverHoldsKey('');

    await EncryptionService.ensureInitialized();

    expect(requests.where((r) => r.method == 'PUT'), hasLength(1));
    expect(
      jsonDecode(requests.firstWhere((r) => r.method == 'PUT').body)['publicKey'],
      stored,
    );
  });

  test('a device replaces a server key that is not its own', () async {
    final stored = await storeKeypairOnDevice();
    final requests = serverHoldsKey('another-device-key');

    await EncryptionService.ensureInitialized();

    final puts = requests.where((r) => r.method == 'PUT').toList();
    expect(puts, hasLength(1));
    expect(jsonDecode(puts.single.body)['publicKey'], stored);
  });

  test('uploads nothing when the server already has this device\'s key', () async {
    final stored = await storeKeypairOnDevice();
    final requests = serverHoldsKey(stored);

    await EncryptionService.ensureInitialized();

    expect(requests.where((r) => r.method == 'PUT'), isEmpty);
  });

  test('registerKeyQuietly does not throw when the server is unreachable', () async {
    await storeKeypairOnDevice();
    ApiService.client = MockClient((request) async => throw http.ClientException('offline'));

    await EncryptionService.registerKeyQuietly();
  });

  test('concurrent startup calls create one keypair, not two', () async {
    final requests = serverHoldsKey(null);

    await Future.wait([
      EncryptionService.ensureInitialized(),
      EncryptionService.ensureInitialized(),
    ]);

    expect(requests.where((r) => r.method == 'PUT'), hasLength(1));
  });
}
