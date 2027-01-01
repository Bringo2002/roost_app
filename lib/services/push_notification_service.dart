import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:roost_app/services/handled_error_reporting.dart';
import 'package:roost_app/firebase_options.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/pages/search/property_detail_page.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';
import 'package:roost_app/services/chat_navigation.dart';
import 'package:roost_app/services/navigator_key.dart';
import 'package:roost_app/services/notification_destination.dart';
import 'package:roost_app/services/notification_inbox_api.dart';
import 'package:roost_app/theme/app_colors.dart';
import 'package:roost_app/utils/availability_prompt.dart';
import 'package:roost_app/utils/chat_notification.dart';
import 'package:roost_app/widgets/availability_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Handles FCM messages that arrive while the app is backgrounded or
/// terminated. Runs in a separate background isolate on Android, which
/// does not share the main isolate's Firebase instance -- it must
/// initialize its own. Deliberately minimal: for 'notification'-type
/// payloads (which is all this app sends, see FirebasePushService on the
/// backend), the OS already displays the system tray notification on its
/// own without any code here. This handler exists only so FCM has
/// somewhere to route the message and doesn't drop it.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

class NotificationItem {
  final String id;
  final String title;
  final String body;
  final DateTime timestamp;
  bool isRead;
  final String type; // 'chat', 'booking', 'listing', 'system'
  final Map<String, dynamic>? payload;

  NotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.timestamp,
    this.isRead = false,
    this.type = 'system',
    this.payload,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'timestamp': timestamp.toIso8601String(),
    'isRead': isRead,
    'type': type,
    if (payload != null) 'payload': payload,
  };

  factory NotificationItem.fromJson(Map<String, dynamic> json) =>
      NotificationItem(
        id: json['id'] ?? '',
        title: json['title'] ?? '',
        body: json['body'] ?? '',
        timestamp: json['timestamp'] != null
            ? DateTime.tryParse(json['timestamp']) ?? DateTime.now()
            : DateTime.now(),
        isRead: json['isRead'] == true,
        type: json['type'] ?? 'system',
        payload: json['payload'] is Map<String, dynamic>
            ? json['payload']
            : null,
      );
}

/// Manages push notifications, user-scoped history, and device token registration for Roost.
class PushNotificationService {
  PushNotificationService._();

  static String? _fcmToken;
  static const String _baseEnabledKey = 'push_notifications_enabled';
  static const String _baseHistoryKey = 'notification_history_v2';

  /// ValueNotifier exposing unread notification count across the app
  static final ValueNotifier<int> unreadCountNotifier = ValueNotifier<int>(0);

  /// In-memory notification list for active user
  static List<NotificationItem> _notifications = [];

  /// Bumped by every local change, so a slower [sync] cannot undo it.
  static int _revision = 0;

  /// Replaces the cached list with the server's. Keeps the cache when signed
  /// out, offline, or talking to a backend without the list.
  static Future<void> sync() async {
    try {
      if (await AuthService.getToken() == null) return;
      final key = await _getHistoryKey();
      final revision = _revision;
      final items = await NotificationInboxApi.fetch();
      // The account or the list changed while the request was in flight.
      if (revision != _revision || key != await _getHistoryKey()) return;
      _notifications = [
        ...items,
        // The welcome entry exists only on this device.
        ..._notifications.where((n) => n.id.startsWith('welcome_')),
      ];
      await _saveToStorage();
      _updateUnreadCount();
    } catch (e) {
      debugPrint('PushNotificationService: failed to sync notifications: $e');
    }
  }

  static bool _onServer(String id) =>
      id.startsWith(NotificationInboxApi.idPrefix);

  /// Sends a change to the server without holding up the screen. If it
  /// fails, the next [sync] shows the server's state again.
  static void _send(Future<void> Function() change) {
    unawaited(
      change().catchError((Object e) {
        debugPrint('PushNotificationService: failed to update the server: $e');
      }),
    );
  }

  static Future<String> _getHistoryKey() async {
    try {
      final email = await AuthService.getUserEmail();
      if (email != null && email.isNotEmpty) {
        final sanitized = email.toLowerCase().replaceAll(
          RegExp(r'[^a-z0-9_]'),
          '_',
        );
        return '${_baseHistoryKey}_$sanitized';
      }
    } catch (e) {
      debugPrint('PushNotificationService: failed to resolve history key: $e');
    }
    return '${_baseHistoryKey}_guest';
  }

  static Future<String> _getEnabledKey() async {
    try {
      final email = await AuthService.getUserEmail();
      if (email != null && email.isNotEmpty) {
        final sanitized = email.toLowerCase().replaceAll(
          RegExp(r'[^a-z0-9_]'),
          '_',
        );
        return '${_baseEnabledKey}_$sanitized';
      }
    } catch (e) {
      debugPrint('PushNotificationService: failed to resolve enabled key: $e');
    }
    return '${_baseEnabledKey}_guest';
  }

  /// Initializes notification channels, loads user settings, requests
  /// permission, and registers the real device token with the backend.
  static Future<void> initialize() async {
    await reloadForUser();
    unawaited(sync());

    if (await isEnabled()) await _registerDevice();

    // Foreground messages: unlike background/terminated, the OS does NOT
    // auto-display these, so route them through the existing in-app
    // banner + local history.
    await _foregroundSub?.cancel();
    _foregroundSub = FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final partnerId = ChatNotification.partnerIdFrom(message.data);
      // The conversation is already on screen and refreshing itself, so a
      // banner for it would only be noise.
      if (partnerId != null && ChatNotification.isOpenWith(partnerId)) {
        unawaited(markChatRead(partnerId));
        return;
      }

      final context = navigatorKey.currentContext;
      // Sync afterwards, so the local entry is replaced by the server's.
      unawaited(
        addNotification(
          title: message.notification?.title ?? 'Roost',
          body: message.notification?.body ?? '',
          type: message.data['type'] ?? 'system',
          payload: message.data,
          context: (context != null && context.mounted) ? context : null,
          onTap: () => _navigateForPayload(
            message.data,
            title: message.notification?.title,
            body: message.notification?.body,
          ),
        ).then((_) => sync()),
      );
    });

    // User tapped a notification while the app was backgrounded.
    await _openedAppSub?.cancel();
    _openedAppSub = FirebaseMessaging.onMessageOpenedApp.listen(
      _handleNotificationOpened,
    );

    // App was launched by tapping a notification from a fully terminated
    // state -- record it the same way once history has loaded.
    final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) {
      await _handleNotificationOpened(initialMessage);
    }
  }

  /// Stands in for the system permission prompt, in tests.
  @visibleForTesting
  static Future<bool> Function()? requestPermissionOverride;

  static Future<bool> _requestPermission() async {
    final override = requestPermissionOverride;
    if (override != null) return override();
    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    return settings.authorizationStatus != AuthorizationStatus.denied;
  }

  /// Whether the phone's settings refuse this app's notifications.
  static Future<bool> isBlocked() async {
    try {
      final settings = await FirebaseMessaging.instance
          .getNotificationSettings();
      return settings.authorizationStatus == AuthorizationStatus.denied;
    } catch (e) {
      debugPrint('PushNotificationService: permission unknown: $e');
      return false;
    }
  }

  /// Asks for permission, registers this device's token and follows its
  /// rotations. Returns false when permission is refused. Failures are
  /// logged, never thrown.
  static Future<bool> _registerDevice() async {
    var allowed = true;
    try {
      allowed = await _requestPermission();

      _fcmToken = await FirebaseMessaging.instance.getToken();
      await registerTokenWithBackend(_fcmToken);

      // Token can rotate (reinstall, expiry) -- keep the backend in sync.
      // This runs every time the home page is built (e.g. after switching
      // accounts), so drop the previous listener rather than stacking one.
      await _tokenRefreshSub?.cancel();
      _tokenRefreshSub = FirebaseMessaging.instance.onTokenRefresh.listen((
        newToken,
      ) {
        _fcmToken = newToken;
        registerTokenWithBackend(newToken);
      });
    } catch (e) {
      debugPrint('PushNotificationService: device registration failed: $e');
    }
    return allowed;
  }

  static StreamSubscription<String>? _tokenRefreshSub;
  static StreamSubscription<RemoteMessage>? _foregroundSub;
  static StreamSubscription<RemoteMessage>? _openedAppSub;

  /// Records a notification the user tapped (from the system tray, while
  /// backgrounded or after a cold start) and navigates to the relevant
  /// screen based on the notification type.
  static Future<void> _handleNotificationOpened(RemoteMessage message) async {
    await addNotification(
      title: message.notification?.title ?? 'Roost',
      body: message.notification?.body ?? '',
      type: message.data['type'] ?? 'system',
      payload: message.data,
    );
    unawaited(sync());
    _navigateForPayload(
      message.data,
      title: message.notification?.title,
      body: message.notification?.body,
    );
  }

  /// Central routing logic: decides which screen to open based on the
  /// notification's data payload. Called from both tap-to-open and
  /// foreground banner "VIEW" actions.
  static void _navigateForPayload(
    Map<String, dynamic> data, {
    String? title,
    String? body,
  }) {
    // Chat messages → open conversation
    final partnerId = ChatNotification.partnerIdFrom(data);
    if (partnerId != null) {
      ChatNavigation.openChatWith(partnerId);
      return;
    }

    // Availability prompts → answer them in place
    final promptId = AvailabilityPrompt.propertyIdFrom(data);
    if (promptId != null) {
      final context = navigatorKey.currentState?.overlay?.context;
      if (context != null) {
        showAvailabilitySheet(context, propertyId: promptId, details: body);
      }
      return;
    }

    // Applications and account notices
    final overlay = navigatorKey.currentState?.overlay?.context;
    if (overlay != null &&
        NotificationDestination.open(
          overlay,
          data,
          title: title ?? 'Roost',
          body: body ?? '',
        )) {
      return;
    }

    final type = data['type'] as String? ?? '';
    final propertyId = data['propertyId'] as String?;

    // Property-related notifications → open listing detail
    const propertyTypes = {
      'photo_approved', 'photo_rejected', 'documents_approved',
      'listing_under_review', 'listing_kept_hidden', 'listing_restored',
      'listing_needs_changes', 'listing_marked_rented',
      'availability_confirmed',
    };

    if (propertyTypes.contains(type) && propertyId != null) {
      _openPropertyDetail(propertyId);
      return;
    }
  }

  /// Fetches a property by ID and navigates to its detail page.
  static Future<void> _openPropertyDetail(String propertyId) async {
    try {
      final context = navigatorKey.currentContext;
      final res = await ApiService.get('/api/properties/$propertyId');
      final property = Property.fromJson(res);
      if (context != null && context.mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => PropertyDetailPage(property: property)),
        );
      }
    } catch (e) {
      debugPrint('PushNotificationService: failed to open property $propertyId: $e');
    }
  }

  /// Reloads notifications and preferences for the currently logged-in user profile
  static Future<void> reloadForUser() async {
    await _loadFromStorage();
  }

  /// Checks if push notifications are enabled for current user (defaults to true)
  static Future<bool> isEnabled() async {
    final key = await _getEnabledKey();
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(key) ?? true;
  }

  /// Enables or disables push notifications for current user
  /// Returns whether notifications can now arrive.
  static Future<bool> setEnabled(bool enabled) async {
    final key = await _getEnabledKey();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, enabled);
    if (enabled) return _registerDevice();
    // Android shows background pushes itself, so the server has to stop
    // sending them. A local flag alone cannot.
    await _tokenRefreshSub?.cancel();
    _tokenRefreshSub = null;
    await unregisterTokenFromBackend();
    return false;
  }

  /// Sends device FCM token to `/api/users/me/fcm-token`
  static Future<void> registerTokenWithBackend(String? token) async {
    if (token == null || token.isEmpty) return;
    try {
      await ApiService.post('/api/users/me/fcm-token', {'fcmToken': token});
    } catch (e) {
      debugPrint('PushNotificationService: failed to register FCM token: $e');
    }
  }

  /// Best-effort: tells the backend this device no longer belongs to the
  /// signed-in account, so the next person to sign in on it does not
  /// receive the previous account's pushes. Must run while the auth token
  /// is still stored, i.e. before logout clears it. Logout passes
  /// [signOutOnRefusal] as false, so a refusal cannot start another logout.
  static Future<void> unregisterTokenFromBackend({
    bool signOutOnRefusal = true,
  }) async {
    // Names this device, so the account's other devices keep their pushes.
    // Without it the backend removes them all.
    final token = await _deviceToken();
    try {
      await ApiService.delete(
        '/api/users/me/fcm-token',
        signOutOnRefusal: signOutOnRefusal,
        extraHeaders: {if (token != null) 'X-Device-Token': token},
      ).timeout(const Duration(seconds: 3));
    } catch (e) {
      debugPrint('PushNotificationService: failed to unregister FCM token: $e');
    }
  }

  /// Stands in for the token Firebase would give, in tests.
  @visibleForTesting
  static set debugDeviceToken(String? token) => _fcmToken = token;

  static Future<String?> _deviceToken() async {
    try {
      return _fcmToken ??= await FirebaseMessaging.instance.getToken().timeout(
        const Duration(seconds: 3),
      );
    } catch (e) {
      debugPrint('PushNotificationService: no device token: $e');
      return null;
    }
  }

  /// Returns all stored notifications for active user
  static List<NotificationItem> getNotifications() {
    return List.unmodifiable(_notifications);
  }

  /// Adds a new incoming notification, saves to active user storage, and notifies listeners
  static Future<void> addNotification({
    required String title,
    required String body,
    String type = 'system',
    Map<String, dynamic>? payload,
    BuildContext? context,
    VoidCallback? onTap,
  }) async {
    if (!await isEnabled()) return;

    final item = NotificationItem(
      id: 'notif_${DateTime.now().millisecondsSinceEpoch}_${_notifications.length}',
      title: title,
      body: body,
      timestamp: DateTime.now(),
      isRead: false,
      type: type,
      payload: payload,
    );

    _revision++;
    _notifications.insert(0, item);
    await _saveToStorage();
    _updateUnreadCount();

    if (context != null && context.mounted) {
      showInAppBanner(context, title: title, body: body, onTap: onTap);
    }
  }

  /// Marks a specific notification as read
  static Future<void> markAsRead(String id) async {
    final index = _notifications.indexWhere((n) => n.id == id);
    if (index != -1 && !_notifications[index].isRead) {
      _revision++;
      _notifications[index].isRead = true;
      if (_onServer(id)) _send(() => NotificationInboxApi.markRead(id));
      await _saveToStorage();
      _updateUnreadCount();
    }
  }

  /// Marks the entries for the conversation with [partnerId] as read, once
  /// the user has seen it. Syncs first: the entry may not be here yet.
  static Future<void> markChatRead(int partnerId) async {
    await sync();
    final seen = _notifications
        .where(
          (n) =>
              !n.isRead &&
              n.payload != null &&
              ChatNotification.partnerIdFrom(n.payload!) == partnerId,
        )
        .map((n) => n.id)
        .toList();
    for (final id in seen) {
      await markAsRead(id);
    }
  }

  /// Marks all notifications as read for active user
  static Future<void> markAllAsRead() async {
    bool changed = false;
    for (var n in _notifications) {
      if (!n.isRead) {
        n.isRead = true;
        changed = true;
      }
    }
    if (changed) {
      _revision++;
      if (_notifications.any((n) => _onServer(n.id))) {
        _send(NotificationInboxApi.markAllRead);
      }
      await _saveToStorage();
      _updateUnreadCount();
    }
  }

  /// Deletes one notification from the active user's history.
  ///
  /// The entry leaves the in-memory list before the first `await`, so a
  /// caller can rebuild from [getNotifications] straight away.
  static Future<void> remove(String id) async {
    _revision++;
    _notifications.removeWhere((n) => n.id == id);
    if (_onServer(id)) _send(() => NotificationInboxApi.delete(id));
    _updateUnreadCount();
    await _saveToStorage();
  }

  /// Clears notification history for active user
  static Future<void> clearAll() async {
    _revision++;
    if (_notifications.any((n) => _onServer(n.id))) {
      _send(NotificationInboxApi.deleteAll);
    }
    _notifications.clear();
    await _saveToStorage();
    _updateUnreadCount();
  }

  /// Displays an in-app banner for incoming notifications
  static void showInAppBanner(
    BuildContext context, {
    required String title,
    required String body,
    VoidCallback? onTap,
  }) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.surfaceContainer,
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Colors.white24, width: 0.5),
        ),
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.notifications_active_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    body,
                    style: TextStyle(color: Colors.grey[400], fontSize: 12),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        action: onTap != null
            ? SnackBarAction(
                label: 'VIEW',
                textColor: Colors.white,
                onPressed: onTap,
              )
            : null,
      ),
    );
  }

  /// Legacy method for backward compatibility
  static void showInAppNotification(
    BuildContext context, {
    required String title,
    required String body,
    VoidCallback? onTap,
  }) {
    showInAppBanner(context, title: title, body: body, onTap: onTap);
  }

  static Future<void> _loadFromStorage() async {
    try {
      final key = await _getHistoryKey();
      final prefs = await SharedPreferences.getInstance();
      final rawJson = prefs.getString(key);
      if (rawJson != null && rawJson.isNotEmpty) {
        final List decoded = jsonDecode(rawJson);
        _notifications = decoded
            .map((j) => NotificationItem.fromJson(j))
            .toList();
      } else {
        // Initial welcome notification unique to this new user profile
        _notifications = [
          NotificationItem(
            id: 'welcome_${DateTime.now().millisecondsSinceEpoch}',
            title: 'Welcome to Roost!',
            body:
                'Find verified rental listings near you in Nairobi. Save properties and chat directly with landlords.',
            timestamp: DateTime.now(),
            isRead: false,
            type: 'system',
          ),
        ];
        await _saveToStorage();
      }
    } catch (e, stack) {
      HandledErrorReporting.report('saved notifications read', e, stack);
      _notifications = [];
    }
    _updateUnreadCount();
  }

  static Future<void> _saveToStorage() async {
    try {
      final key = await _getHistoryKey();
      final prefs = await SharedPreferences.getInstance();
      final rawJson = jsonEncode(
        _notifications.map((n) => n.toJson()).toList(),
      );
      await prefs.setString(key, rawJson);
    } catch (e) {
      debugPrint('PushNotificationService: failed to persist notification history: $e');
    }
  }

  static void _updateUnreadCount() {
    final count = _notifications.where((n) => !n.isRead).length;
    unreadCountNotifier.value = count;
  }
}
