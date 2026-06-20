import 'package:flutter/material.dart';
import '../../../core/utils/error_messages.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../app/theme.dart';
import '../../../core/models/event.dart';
import '../../../core/repositories/event_repository.dart';

final myEventsProvider = FutureProvider.autoDispose<List<Event>>((ref) async {
  return ref.read(eventRepoProvider).getMyEvents();
});

class MyEventsScreen extends ConsumerWidget {
  const MyEventsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eventsAsync = ref.watch(myEventsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('My Events')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/event/create'),
        backgroundColor: AppTheme.primary,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('Post Event', style: TextStyle(color: Colors.white)),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(myEventsProvider),
        child: eventsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text(friendlyError(e, fallback: "Couldn't load your events. Pull down to refresh."))),
          data: (events) => events.isEmpty
            ? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.event_busy_outlined, size: 64, color: Colors.grey),
                SizedBox(height: 16),
                Text('You have no events yet.', style: TextStyle(color: Colors.grey)),
                SizedBox(height: 8),
                Text('Tap + to post your first event.', style: TextStyle(color: Colors.grey, fontSize: 13)),
              ]))
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: events.length,
                itemBuilder: (_, i) => _EventTile(event: events[i]),
              ),
        ),
      ),
    );
  }
}

class _EventTile extends StatelessWidget {
  final Event event;
  const _EventTile({required this.event});

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('EEE, MMM d • h:mm a');
    final statusColor = switch (event.status) {
      'approved' => Colors.green,
      'rejected' => Colors.red,
      _ => Colors.orange,
    };
    final statusLabel = switch (event.status) {
      'approved' => '✅ Approved',
      'rejected' => '❌ Rejected',
      _ => '⏳ Pending Review',
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: event.coverImageUrl != null
            ? Image.network(event.coverImageUrl!, width: 60, height: 60, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(width: 60, height: 60, color: AppTheme.primary.withValues(alpha: 0.1),
                  child: const Icon(Icons.event, color: AppTheme.primary)))
            : Container(width: 60, height: 60, color: AppTheme.primary.withValues(alpha: 0.1),
                child: const Icon(Icons.event, color: AppTheme.primary)),
        ),
        title: Text(event.title, style: const TextStyle(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 4),
          Text(fmt.format(event.startsAt), style: const TextStyle(color: Colors.grey, fontSize: 12)),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6)),
            child: Text(statusLabel, style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.w600)),
          ),
        ]),
        trailing: const Icon(Icons.chevron_right, color: Colors.grey),
        onTap: () => context.push('/event/${event.id}'),
      ),
    );
  }
}