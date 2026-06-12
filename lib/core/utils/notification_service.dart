import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../supabase_client.dart';

final notificationServiceProvider = Provider((ref) => NotificationService());

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await NotificationService().showLocalNotification(message);
}

class NotificationService {
  final _messaging = FirebaseMessaging.instance;
  final _localNotifications = FlutterLocalNotificationsPlugin();

  static const _channelId = 'dspot_notifications';
  static const _channelName = 'DSpot Notifications';

  Future<void> initialize() async {
    // Request permission
    await _messaging.requestPermission(
      alert: true, badge: true, sound: true);

    // Setup local notifications
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _localNotifications.initialize(
      const InitializationSettings(android: androidSettings),
    );

    // Create notification channel
    await _localNotifications
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(const AndroidNotificationChannel(
        _channelId, _channelName,
        importance: Importance.high,
      ));

    // Handle foreground messages
    FirebaseMessaging.onMessage.listen((message) {
      showLocalNotification(message);
    });

    // Save FCM token to Supabase
    await _saveToken();

    // Listen for token refresh
    _messaging.onTokenRefresh.listen(_updateToken);
  }

  Future<void> showLocalNotification(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;
    await _localNotifications.show(
      notification.hashCode,
      notification.title,
      notification.body,
      const NotificationDetails(android: AndroidNotificationDetails(
        _channelId, _channelName,
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      )),
    );
  }

  Future<void> _saveToken() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return;
    final token = await _messaging.getToken();
    if (token == null) return;
    await supabase.from('profiles').update({'fcm_token': token}).eq('id', uid);
  }

  Future<void> _updateToken(String token) async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return;
    await supabase.from('profiles').update({'fcm_token': token}).eq('id', uid);
  }
}