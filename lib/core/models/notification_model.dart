class AppNotification {
  final String id, userId, title, body, type;
  final bool isRead;
  final String? placeId, eventId;
  final DateTime createdAt;

  const AppNotification({
    required this.id, required this.userId, required this.title,
    required this.body, required this.type, required this.isRead,
    required this.createdAt, this.placeId, this.eventId,
  });

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
    id: j['id'], userId: j['user_id'], title: j['title'],
    body: j['body'], type: j['type'], isRead: j['is_read'] ?? false,
    createdAt: DateTime.parse(j['created_at']),
    placeId: j['place_id'], eventId: j['event_id'],
  );
}