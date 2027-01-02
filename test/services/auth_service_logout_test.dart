import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';
import 'package:roost_app/services/chat_outbox.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late int unregisterCalls;

  setUp(() {
    unregisterCalls = 0;
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    AuthService.getTokenOverride = () async => 'rejected-token';
    AuthService.refreshTokenOverride = () async => false;
    ApiService.client = MockClient((request) async {
      if (request.method == 'DELETE') unregisterCalls++;
      // Answering 200 eventually lets a looping build fail, not hang.
      return http.Response('', unregisterCalls > 5 ? 200 : 401);
    });
  });

  tearDown(() {
    ApiService.client = http.Client();
    AuthService.getTokenOverride = null;
    AuthService.refreshTokenOverride = null;
  });

  test('a refused unregister does not start another sign-out', () async {
    await AuthService.logout();
    await pumpEventQueue();

    expect(unregisterCalls, 1);
  });

  test('calls made together share one sign-out', () async {
    await Future.wait([AuthService.logout(), AuthService.logout()]);

    expect(unregisterCalls, 1);
  });

  test('signing out drops unsent chat messages', () async {
    final before = ChatOutbox.forPartner(2);

    await AuthService.logout();

    expect(ChatOutbox.forPartner(2), isNot(same(before)));
  });

  test('a later sign-out still runs', () async {
    await AuthService.logout();
    await AuthService.logout();

    expect(unregisterCalls, 2);
  });
}
