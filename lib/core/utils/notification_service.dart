import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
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

  static bool _tzReady = false;

  /// Loads the timezone database once. Target market is Ethiopia, so we pin
  /// the local zone to Addis Ababa for correct scheduled-reminder times.
  static void _ensureTimezone() {
    if (_tzReady) return;
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Africa/Addis_Ababa'));
    _tzReady = true;
  }

  Future<void> initialize() async {
    _ensureTimezone();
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

  /// Stable per-event notification id derived from the event UUID, so the same
  /// event always maps to the same scheduled reminder (and can be cancelled).
  int _reminderId(String eventId) => eventId.hashCode & 0x7fffffff;

  /// Schedules an on-device reminder ~3 hours before [startsAt]. No-op if the
  /// event is less than 3 hours away (nothing useful to remind about).
  Future<void> scheduleEventReminder({
    required String eventId,
    required String title,
    required DateTime startsAt,
  }) async {
    _ensureTimezone();
    final remindAt = startsAt.subtract(const Duration(hours: 3));
    if (remindAt.isBefore(DateTime.now())) return;

    await _localNotifications.zonedSchedule(
      _reminderId(eventId),
      'Starting soon: $title',
      'Your event starts in about 3 hours. See you there! 🎉',
      tz.TZDateTime.from(remindAt, tz.local),
      const NotificationDetails(android: AndroidNotificationDetails(
        _channelId, _channelName,
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      )),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  Future<void> cancelEventReminder(String eventId) async {
    await _localNotifications.cancel(_reminderId(eventId));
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