import 'package:flutter/material.dart';
import '../../core/utils/error_messages.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../../app/theme.dart';
import '../../core/models/notification_model.dart';
import '../../core/repositories/notification_repository.dart';
import 'dart:async';

final notificationsProvider = FutureProvider.autoDispose<List<AppNotification>>((ref) async {
  return ref.read(notificationRepoProvider).getNotifications();
});

final unreadCountProvider = FutureProvider.autoDispose<int>((ref) async {
  return ref.read(notificationRepoProvider).getUnreadCount();
});

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  // Ids removed optimistically so a dismissed item leaves the tree immediately,
  // before the async delete + provider refetch complete.
  final Set<String> _dismissedIds = {};

  @override
  Widget build(BuildContext context) {
    final notificationsAsync = ref.watch(notificationsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'mark_all') {
                await ref.read(notificationRepoProvider).markAllAsRead();
                ref.invalidate(notificationsProvider);
                ref.invalidate(unreadCountProvider);
              } else if (value == 'clear_all') {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Clear all notifications?'),
                    content: const Text('This will permanently delete all your notifications.'),
                    actions: [
                      Row(children: [
                        Expanded(child: OutlinedButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Cancel'))),
                        const SizedBox(width: 12),
                        Expanded(child: ElevatedButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                          child: const Text('Clear All'))),
                      ]),
                    ],
                  ),
                );
                if (confirm == true && context.mounted) {
                  await ref.read(notificationRepoProvider).clearAll();
                  ref.invalidate(notificationsProvider);
                  ref.invalidate(unreadCountProvider);
                }
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'mark_all', child: Row(children: [
                Icon(Icons.done_all, size: 18, color: Colors.grey),
                SizedBox(width: 10),
                Text('Mark all as read'),
              ])),
              const PopupMenuItem(value: 'clear_all', child: Row(children: [
                Icon(Icons.delete_outline, size: 18, color: Colors.red),
                SizedBox(width: 10),
                Text('Clear all', style: TextStyle(color: Colors.red)),
              ])),
            ],
          ),
        ],
      ),
      body: notificationsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(friendlyError(e, fallback: "Couldn't load notifications. Pull down to refresh."))),
        data: (all) {
          final notifications = all.where((n) => !_dismissedIds.contains(n.id)).toList();
          return notifications.isEmpty
          ? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.notifications_none, size: 64, color: Colors.grey),
              SizedBox(height: 16),
              Text('No notifications yet', style: TextStyle(color: Colors.grey, fontSize: 16)),
            ]))
          : RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(notificationsProvider);
                ref.invalidate(unreadCountProvider);
              },
              child: ListView.separated(
                itemCount: notifications.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) => Dismissible(
                  key: Key(notifications[i].id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    color: Colors.red,
                    child: const Icon(Icons.delete_outline, color: Colors.white)),
                  onDismissed: (_) {
  final id = notifications[i].id;
  // Remove from the tree synchronously so Dismissible's contract is met.
  setState(() => _dismissedIds.add(id));
  unawaited(ref.read(notificationRepoProvider).deleteNotification(id));
  unawaited(Future.microtask(() {
    ref.invalidate(notificationsProvider);
    ref.invalidate(unreadCountProvider);
  }));
},
                  child: _NotificationTile(
                    notification: notifications[i],
                    onTap: () async {
                      await ref.read(notificationRepoProvider).markAsRead(notifications[i].id);
                      ref.invalidate(notificationsProvider);
                      ref.invalidate(unreadCountProvider);
                      if (!context.mounted) return;
                      if (notifications[i].placeId != null) {
                        context.push('/place/${notifications[i].placeId}');
                      } else if (notifications[i].eventId != null) {
                        context.push('/event/${notifications[i].eventId}');
                      }
                    },
                  ),
                ),
              ),
            );
        },
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final AppNotification notification;
  final VoidCallback onTap;
  const _NotificationTile({required this.notification, required this.onTap});

  IconData _getIcon() {
    switch (notification.type) {
      case 'place_approved': return Icons.storefront;
      case 'place_rejected': return Icons.storefront_outlined;
      case 'event_approved': return Icons.event;
      case 'event_rejected': return Icons.event_outlined;
      case 'claim_approved': return Icons.verified;
      case 'claim_rejected': return Icons.verified_outlined;
      case 'new_place':      return Icons.location_pin;
      case 'new_event':      return Icons.celebration;
      case 'announcement':   return Icons.campaign;
      default:               return Icons.notifications;
    }
  }

  Color _getColor() {
    if (notification.type.contains('rejected')) return Colors.red;
    if (notification.type.contains('approved')) return Colors.green;
    if (notification.type == 'announcement') return AppTheme.accent;
    return AppTheme.primary;
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        color: notification.isRead ? null : AppTheme.primary.withValues(alpha: 0.05),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(children: [
          Container(
            width: 44, height: 44,
            decoration: BoxDecoration(
              color: _getColor().withValues(alpha: 0.12),
              shape: BoxShape.circle),
            child: Icon(_getIcon(), color: _getColor(), size: 22)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(notification.title,
                style: TextStyle(
                  fontWeight: notification.isRead ? FontWeight.w500 : FontWeight.w700,
                  fontSize: 14))),
              if (!notification.isRead)
                Container(width: 8, height: 8,
                  decoration: const BoxDecoration(
                    color: AppTheme.primary, shape: BoxShape.circle)),
            ]),
            const SizedBox(height: 3),
            Text(notification.body,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 4),
            Text(timeago.format(notification.createdAt),
              style: const TextStyle(color: Colors.grey, fontSize: 11)),
          ])),
        ]),
      ),
    );
  }
}