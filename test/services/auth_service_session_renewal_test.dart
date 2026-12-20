import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/services/auth_service.dart';

/// A token JwtDecoder can read, expiring at [expires]. The signature is a
/// placeholder, because the app never checks it.
String _jwt(DateTime expires) {
  String part(Object value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  final exp = expires.millisecondsSinceEpoch ~/ 1000;
  return '${part({'alg': 'HS256'})}.${part({'sub': 'ada@example.com', 'exp': exp})}.signature';
}

DateTime _in(Duration d) => DateTime.now().add(d);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  var refreshCalls = 0;

  setUp(() {
    refreshCalls = 0;
    AuthService.refreshTokenOverride = () async {
      refreshCalls++;
      return true;
    };
  });

  tearDown(() {
    AuthService.getTokenOverride = null;
    AuthService.refreshTokenOverride = null;
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  group('shouldRenew', () {
    test('a token that was just issued is not due', () {
      expect(AuthService.shouldRenew(_jwt(_in(const Duration(days: 30)))), isFalse);
    });

    test('a token more than a day old is due', () {
      expect(AuthService.shouldRenew(_jwt(_in(const Duration(days: 28)))), isTrue);
      expect(AuthService.shouldRenew(_jwt(_in(const Duration(hours: 1)))), isTrue);
    });

    test('a token that cannot be read is not due', () {
      expect(AuthService.shouldRenew('not-a-jwt'), isFalse);
    });
  });

  group('isLoggedIn', () {
    test('a fresh session is not renewed', () async {
      AuthService.getTokenOverride =
          () async => _jwt(_in(const Duration(days: 30)));

      expect(await AuthService.isLoggedIn(), isTrue);
      await settle();

      expect(refreshCalls, 0);
    });

    test('a session more than a day old is renewed in the background',
        () async {
      AuthService.getTokenOverride =
          () async => _jwt(_in(const Duration(days: 20)));

      expect(await AuthService.isLoggedIn(), isTrue);
      await settle();

      expect(refreshCalls, 1);
    });

    test('nobody waits for the renewal to finish', () async {
      final slow = Completer<bool>();
      AuthService.refreshTokenOverride = () {
        refreshCalls++;
        return slow.future;
      };
      AuthService.getTokenOverride =
          () async => _jwt(_in(const Duration(days: 20)));

      // Resolves although the renewal is still pending.
      expect(await AuthService.isLoggedIn(), isTrue);
      expect(refreshCalls, 1);

      slow.complete(true);
      await settle();
    });

    test('a renewal that is still running is not started twice', () async {
      final slow = Completer<bool>();
      AuthService.refreshTokenOverride = () {
        refreshCalls++;
        return slow.future;
      };
      AuthService.getTokenOverride =
          () async => _jwt(_in(const Duration(days: 20)));

      await AuthService.isLoggedIn();
      await AuthService.isLoggedIn();
      expect(refreshCalls, 1);

      slow.complete(true);
      await settle();
      await AuthService.isLoggedIn();
      await settle();

      expect(refreshCalls, 2);
    });

    test('a renewal that fails keeps the user signed in', () async {
      AuthService.refreshTokenOverride = () async {
        refreshCalls++;
        return false;
      };
      AuthService.getTokenOverride =
          () async => _jwt(_in(const Duration(days: 20)));

      expect(await AuthService.isLoggedIn(), isTrue);
      await settle();

      expect(refreshCalls, 1);
    });

    test('a renewal that throws keeps the user signed in', () async {
      AuthService.refreshTokenOverride = () async {
        refreshCalls++;
        throw StateError('server down');
      };
      AuthService.getTokenOverride =
          () async => _jwt(_in(const Duration(days: 20)));

      expect(await AuthService.isLoggedIn(), isTrue);
      await settle();

      expect(refreshCalls, 1);
    });
  });
}
