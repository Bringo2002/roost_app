import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';
import 'package:roost_app/services/push_notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _page =
    '{"items":[{"id":5,"type":"chat","title":"Amina","body":"Sent you a message",'
    '"data":{"type":"chat","senderId":"9"},"read":false,'
    '"createdAt":"2026-12-27T10:00:00Z"}]}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<String> requests;
  late int status;

  setUp(() async {
    requests = [];
    status = 200;
    SharedPreferences.setMockInitialValues({});
    AuthService.getTokenOverride = () async => 'token';
    ApiService.client = MockClient((request) async {
      requests.add('${request.method} ${request.url.path}');
      return http.Response(status == 200 ? _page : '{}', status);
    });
    await PushNotificationService.reloadForUser();
  });

  tearDown(() {
    ApiService.client = http.Client();
    AuthService.getTokenOverride = null;
  });

  List<String> titles() =>
      PushNotificationService.getNotifications().map((n) => n.title).toList();

  test('shows what the server holds, keeping the welcome entry', () async {
    await PushNotificationService.sync();

    expect(titles(), ['Amina', 'Welcome to Roost!']);
    expect(PushNotificationService.unreadCountNotifier.value, 2);
  });

  test('keeps the cached list when the backend has no list yet', () async {
    status = 404;

    await PushNotificationService.sync();

    expect(titles(), ['Welcome to Roost!']);
  });

  test('deleting a server entry deletes it on the server', () async {
    await PushNotificationService.sync();

    await PushNotificationService.remove('server_5');
    await pumpEventQueue();

    expect(requests.last, startsWith('DELETE '));
    expect(requests.last, endsWith('/api/notifications/5'));
  });

  test('seeing a conversation marks its entry read', () async {
    await PushNotificationService.markChatRead(9);
    await pumpEventQueue();

    final entry = PushNotificationService.getNotifications().firstWhere(
      (n) => n.id == 'server_5',
    );
    expect(entry.isRead, isTrue);
    expect(requests.last, endsWith('/api/notifications/5/read'));
  });
}
