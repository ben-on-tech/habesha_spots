import 'package:flutter/material.dart';
import '../../../core/utils/error_messages.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../app/theme.dart';
import '../../../core/repositories/bookmark_repository.dart';

final savedPlacesProvider = FutureProvider.autoDispose<List<Map<String,dynamic>>>((ref) async {
  return ref.read(bookmarkRepoProvider).getSavedPlaces();
});

final savedEventsProvider = FutureProvider.autoDispose<List<Map<String,dynamic>>>((ref) async {
  return ref.read(bookmarkRepoProvider).getSavedEvents();
});

class SavedScreen extends ConsumerWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Saved'),
          actions: [
            Builder(builder: (context) {
              return PopupMenuButton<String>(
                onSelected: (value) async {
                  if (value != 'clear_all') return;
                  final isPlaces = DefaultTabController.of(context).index == 0;
                  final label = isPlaces ? 'places' : 'events';
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text('Clear all saved $label?'),
                      content: Text('This will remove all your saved $label.'),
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
                  if (confirm != true) return;
                  final repo = ref.read(bookmarkRepoProvider);
                  if (isPlaces) {
                    await repo.clearAllPlaces();
                    ref.invalidate(savedPlacesProvider);
                  } else {
                    await repo.clearAllEvents();
                    ref.invalidate(savedEventsProvider);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'clear_all', child: Row(children: [
                    Icon(Icons.delete_outline, size: 18, color: Colors.red),
                    SizedBox(width: 10),
                    Text('Clear all', style: TextStyle(color: Colors.red)),
                  ])),
                ],
              );
            }),
          ],
          bottom: const TabBar(tabs: [
            Tab(text: 'Places'),
            Tab(text: 'Events'),
          ]),
        ),
        body: TabBarView(children: [
          // ── Saved Places ───────────────────────────────
          Consumer(builder: (_, ref, __) {
            final saved = ref.watch(savedPlacesProvider);
            return saved.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text(friendlyError(e, fallback: "Couldn't load your saved items. Pull down to refresh."))),
              data: (items) => items.isEmpty
                ? const _EmptyState('No saved places yet', Icons.storefront_outlined)
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length,
                    itemBuilder: (_, i) {
                      final place = items[i]['places'];
                      if (place == null) return const SizedBox.shrink();
                      return _SavedPlaceTile(place: place);
                    }),
            );
          }),

          // ── Saved Events ───────────────────────────────
          Consumer(builder: (_, ref, __) {
            final saved = ref.watch(savedEventsProvider);
            return saved.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text(friendlyError(e, fallback: "Couldn't load your saved items. Pull down to refresh."))),
              data: (items) => items.isEmpty
                ? const _EmptyState('No saved events yet', Icons.event_outlined)
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: items.length,
                    itemBuilder: (_, i) {
                      final event = items[i]['events'];
                      if (event == null) return const SizedBox.shrink();
                      return _SavedEventTile(event: event);
                    }),
            );
          }),
        ]),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String message;
  final IconData icon;
  const _EmptyState(this.message, this.icon);
  @override
  Widget build(BuildContext context) => Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, size: 64, color: Colors.grey),
    const SizedBox(height: 16),
    Text(message, style: const TextStyle(color: Colors.grey, fontSize: 16)),
  ]));
}

class _SavedPlaceTile extends ConsumerWidget {
  final Map<String, dynamic> place;
  const _SavedPlaceTile({required this.place});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: ListTile(
      contentPadding: const EdgeInsets.all(12),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: place['cover_image_url'] != null
          ? Image.network(place['cover_image_url'], width: 56, height: 56, fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(width: 56, height: 56,
                color: Colors.grey.shade200, child: const Icon(Icons.storefront, color: Colors.grey)))
          : Container(width: 56, height: 56, color: Colors.grey.shade200,
              child: const Icon(Icons.storefront, color: Colors.grey))),
      title: Text(place['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(place['category'] ?? '', style: const TextStyle(color: Colors.grey, fontSize: 12)),
      trailing: IconButton(
        icon: const Icon(Icons.bookmark_remove_outlined, color: Colors.red),
        onPressed: () async {
          await ref.read(bookmarkRepoProvider).removeBookmark(placeId: place['id']);
          ref.invalidate(savedPlacesProvider);
        },
      ),
      onTap: () => context.push('/place/${place['id']}'),
    ),
  );
}

class _SavedEventTile extends ConsumerWidget {
  final Map<String, dynamic> event;
  const _SavedEventTile({required this.event});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final startsAt = DateTime.tryParse(event['starts_at'] ?? '');
    final fmt = DateFormat('EEE, MMM d • h:mm a');
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: event['cover_image_url'] != null
            ? Image.network(event['cover_image_url'], width: 56, height: 56, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(width: 56, height: 56,
                  color: AppTheme.primary.withValues(alpha: 0.1),
                  child: const Icon(Icons.event, color: AppTheme.primary)))
            : Container(width: 56, height: 56, color: AppTheme.primary.withValues(alpha: 0.1),
                child: const Icon(Icons.event, color: AppTheme.primary))),
        title: Text(event['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.w700),
          maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(startsAt != null ? fmt.format(startsAt) : '',
          style: const TextStyle(color: Colors.grey, fontSize: 12)),
        trailing: IconButton(
          icon: const Icon(Icons.bookmark_remove_outlined, color: Colors.red),
          onPressed: () async {
            await ref.read(bookmarkRepoProvider).removeBookmark(eventId: event['id']);
            ref.invalidate(savedEventsProvider);
          },
        ),
        onTap: () => context.push('/event/${event['id']}'),
      ),
    );
  }
}