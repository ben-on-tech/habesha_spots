import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../supabase_client.dart';
import '../models/notification_model.dart';

final notificationRepoProvider = Provider((ref) => NotificationRepository());

class NotificationRepository {
  Future<List<AppNotification>> getNotifications() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return [];
    final data = await supabase
        .from('notifications')
        .select()
        .eq('user_id', uid)
        .order('created_at', ascending: false)
        .limit(50);
    return (data as List).map((j) => AppNotification.fromJson(j)).toList();
  }

  Future<int> getUnreadCount() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return 0;
    final data = await supabase
        .from('notifications')
        .select('id')
        .eq('user_id', uid)
        .eq('is_read', false);
    return (data as List).length;
  }

  Future<void> markAsRead(String notificationId) async {
    await supabase.from('notifications')
        .update({'is_read': true}).eq('id', notificationId);
  }

  Future<void> markAllAsRead() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return;
    await supabase.from('notifications')
        .update({'is_read': true})
        .eq('user_id', uid)
        .eq('is_read', false);
  }
  Future<void> clearAll() async {
  final uid = supabase.auth.currentUser?.id;
  if (uid == null) return;
  await supabase
      .from('notifications')
      .delete()
      .eq('user_id', uid);
}
Future<void> deleteNotification(String id) async {
  await supabase
      .from('notifications')
      .delete()
      .eq('id', id);
}

  /// Admin: broadcast an announcement to every user.
  /// Inserts an in-app notification for all users and pushes FCM to those
  /// with a token. Returns the number of recipients. Reuses the existing
  /// `send-notification` edge function (DB insert + push in one call).
  Future<int> sendAnnouncement({required String title, required String body}) async {
    final profiles = await supabase.from('profiles').select('id, fcm_token');
    final userIds = (profiles as List).map((p) => p['id'] as String).toList();
    final tokens = profiles
        .map((p) => p['fcm_token'])
        .whereType<String>()
        .toList();
    if (userIds.isEmpty) return 0;

    await supabase.functions.invoke('send-notification', body: {
      'tokens': tokens,
      'userIds': userIds,
      'title': title,
      'body': body,
      'type': 'announcement',
    });
    return userIds.length;
  }
}