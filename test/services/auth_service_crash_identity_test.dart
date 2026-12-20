import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/services/auth_service.dart';
import 'package:roost_app/services/crash_reporter.dart';
import '../helpers/fake_crash_reporter.dart';

/// A token JwtDecoder can read. The signature is a placeholder, because the
/// app never checks it.
String _jwt(Map<String, Object?> claims) {
  String part(Object value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  return '${part({'alg': 'HS256'})}.${part(claims)}.signature';
}

int _inOneHour() =>
    DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeCrashReporter fake;

  setUp(() {
    fake = FakeCrashReporter();
    CrashReporting.instance = fake;
    AuthService.saveTokenOverride = (_) async {};
    AuthService.refreshTokenOverride = () async => false;
  });

  tearDown(() {
    CrashReporting.instance = const NoopCrashReporter();
    AuthService.saveTokenOverride = null;
    AuthService.getTokenOverride = null;
    AuthService.refreshTokenOverride = null;
  });

  group('crashUserIdFromToken', () {
    test('reads a numeric uid claim', () {
      expect(AuthService.crashUserIdFromToken(_jwt({'uid': 42})), '42');
    });

    test('accepts a uid sent as digits', () {
      expect(AuthService.crashUserIdFromToken(_jwt({'uid': '42'})), '42');
    });

    test('is null for a token issued before the backend added uid', () {
      expect(
        AuthService.crashUserIdFromToken(_jwt({'sub': 'ada@example.com'})),
        isNull,
      );
    });

    test('never returns an email, even if one is sent as uid', () {
      expect(
        AuthService.crashUserIdFromToken(_jwt({'uid': 'ada@example.com'})),
        isNull,
      );
    });

    test('is null for nothing, an empty string and a token that is not a JWT',
        () {
      expect(AuthService.crashUserIdFromToken(null), isNull);
      expect(AuthService.crashUserIdFromToken(''), isNull);
      expect(AuthService.crashUserIdFromToken('not-a-jwt'), isNull);
    });
  });

  group('crash reports name the signed-in account', () {
    Future<void> signIn(String token) => http.runWithClient(
          () => AuthService.login('ada@example.com', 'secret123'),
          () => MockClient(
            (_) async => http.Response(
              jsonEncode({'token': token}),
              200,
              headers: {'content-type': 'application/json'},
            ),
          ),
        );

    test('after signing in with a token that has a uid', () async {
      await signIn(_jwt({'sub': 'ada@example.com', 'uid': 42}));

      expect(fake.userId, '42');
    });

    test('a sign-in with an older token names nobody', () async {
      await CrashReporting.setUserId('99');

      await signIn(_jwt({'sub': 'ada@example.com'}));

      expect(fake.userId, isNull);
    });

    test('when a saved session is restored', () async {
      AuthService.getTokenOverride = () async =>
          _jwt({'sub': 'ada@example.com', 'uid': 7, 'exp': _inOneHour()});

      expect(await AuthService.isLoggedIn(), isTrue);

      expect(fake.userId, '7');
    });

    test('is cleared at sign-out even when clearing storage fails', () async {
      await CrashReporting.setUserId('42');

      // Secure storage has no test mode here, so logout() throws part-way.
      // The account must already be cleared by then.
      try {
        await AuthService.logout();
      } catch (_) {}

      expect(fake.userId, isNull);
    });
  });
}
