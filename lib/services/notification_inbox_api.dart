import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/push_notification_service.dart';

/// The notification list the backend keeps for the signed-in account.
class NotificationInboxApi {
  NotificationInboxApi._();

  static const String _path = '/api/notifications';

  /// Marks the ids of entries that exist on the server, so they can be told
  /// apart from ones only this device knows about.
  static const String idPrefix = 'server_';

  /// The newest hundred notifications.
  static Future<List<NotificationItem>> fetch() async {
    final response = await ApiService.get('$_path?size=100');
    final items = response['items'] as List<dynamic>;
    return items.map((json) => _item(json as Map<String, dynamic>)).toList();
  }

  /// Marks one server entry as read.
  static Future<void> markRead(String id) async {
    await ApiService.post('$_path/${_serverId(id)}/read');
  }

  /// Marks every entry as read.
  static Future<void> markAllRead() async {
    await ApiService.post('$_path/read-all');
  }

  /// Deletes one server entry.
  static Future<void> delete(String id) async {
    await ApiService.delete('$_path/${_serverId(id)}');
  }

  /// Deletes every entry.
  static Future<void> deleteAll() async {
    await ApiService.delete(_path);
  }

  static String _serverId(String id) => id.substring(idPrefix.length);

  static NotificationItem _item(Map<String, dynamic> json) => NotificationItem(
    id: '$idPrefix${json['id']}',
    title: json['title'] as String,
    body: json['body'] as String,
    timestamp: DateTime.parse(json['createdAt'] as String).toLocal(),
    isRead: json['read'] == true,
    type: json['type'] as String,
    payload: Map<String, dynamic>.from(json['data'] as Map),
  );
}
