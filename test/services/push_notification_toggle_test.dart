import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';
import 'package:roost_app/services/push_notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<String> requests;

  setUp(() {
    requests = [];
    SharedPreferences.setMockInitialValues({});
    AuthService.getTokenOverride = () async => null;
    ApiService.client = MockClient((request) async {
      requests.add('${request.method} ${request.url.path}');
      return http.Response('{"status":"ok"}', 200);
    });
  });

  tearDown(() {
    ApiService.client = http.Client();
    AuthService.getTokenOverride = null;
  });

  test('turning notifications off unregisters the device', () async {
    await PushNotificationService.setEnabled(false);

    expect(await PushNotificationService.isEnabled(), isFalse);
    expect(requests, hasLength(1));
    expect(requests.single, startsWith('DELETE '));
    expect(requests.single, endsWith('/api/users/me/fcm-token'));
  });

  test('turning them on survives Firebase being unavailable', () async {
    await PushNotificationService.setEnabled(true);

    expect(await PushNotificationService.isEnabled(), isTrue);
  });

  test('unregistering names only this device', () async {
    PushNotificationService.debugDeviceToken = 'this-phone';
    addTearDown(() => PushNotificationService.debugDeviceToken = null);
    String? sent;
    ApiService.client = MockClient((request) async {
      sent = request.headers['X-Device-Token'];
      return http.Response('{}', 200);
    });

    await PushNotificationService.unregisterTokenFromBackend();

    expect(sent, 'this-phone');
  });

  test('a refused permission is reported, and the choice is kept', () async {
    PushNotificationService.requestPermissionOverride = () async => false;
    addTearDown(
      () => PushNotificationService.requestPermissionOverride = null,
    );

    expect(await PushNotificationService.setEnabled(true), isFalse);
    expect(await PushNotificationService.isEnabled(), isTrue);
  });
}
