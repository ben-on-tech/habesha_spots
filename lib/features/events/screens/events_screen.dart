import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../app/theme.dart';
import '../../../core/models/event.dart';
import '../../../core/repositories/event_repository.dart';
import '../../../core/utils/constants.dart';

final eventCategoryProvider = StateProvider<String>((ref) => 'all');
final eventsProvider = FutureProvider.family<List<Event>, String>((ref, cat) async {
  return ref.read(eventRepoProvider).getEvents(category: cat);
});

class EventsScreen extends ConsumerWidget {
  const EventsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final category = ref.watch(eventCategoryProvider);
    final eventsAsync = ref.watch(eventsProvider(category));
    return Scaffold(
      appBar: AppBar(title: const Text('Events')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/event/create'),
        backgroundColor: AppTheme.primary,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('Post Event', style: TextStyle(color: Colors.white)),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.refresh(eventsProvider(category)),
        child: CustomScrollView(slivers: [
          SliverToBoxAdapter(child: SizedBox(
            height: 56,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: AppConstants.eventCategories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final cat = AppConstants.eventCategories[i];
                final sel = category == cat['value'];
                return FilterChip(
                  selected: sel, label: Text('${cat['emoji']} ${cat['label']}'),
                  onSelected: (_) => ref.read(eventCategoryProvider.notifier).state = cat['value']!,
                  selectedColor: AppTheme.primary,
                  labelStyle: TextStyle(color: sel ? Colors.white : null, fontWeight: sel ? FontWeight.w600 : null),
                );
              },
            ),
          )),
          eventsAsync.when(
            loading: () => const SliverToBoxAdapter(child: Center(child: Padding(padding: EdgeInsets.all(64), child: CircularProgressIndicator()))),
            error: (e, _) => SliverToBoxAdapter(child: Center(child: Text('Error: $e'))),
            data: (events) => events.isEmpty
              ? const SliverToBoxAdapter(child: Center(child: Padding(
                  padding: EdgeInsets.all(64),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.event_busy, size: 64, color: Colors.grey),
                    SizedBox(height: 16),
                    Text('No upcoming events', style: TextStyle(color: Colors.grey, fontSize: 16)),
                  ]))))
              : SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                  sliver: SliverList(delegate: SliverChildBuilderDelegate(
                    (_, i) => EventCard(event: events[i]), childCount: events.length))),
          ),
        ]),
      ),
    );
  }
}

class EventCard extends StatelessWidget {
  final Event event;
  const EventCard({super.key, required this.event});
  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('EEE, MMM d • h:mm a');
    return GestureDetector(
      onTap: () => context.push('/event/${event.id}'),
      child: Card(margin: const EdgeInsets.only(bottom: 16),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Date block
          Container(width: 72, padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(color: AppTheme.primary, borderRadius: const BorderRadius.horizontal(left: Radius.circular(16))),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(DateFormat('MMM').format(event.startsAt).toUpperCase(),
                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
              Text(DateFormat('d').format(event.startsAt),
                style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800, height: 1.1)),
            ])),
          Expanded(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(event.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16), maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 6),
            Row(children: [
              const Icon(Icons.access_time, size: 13, color: Colors.grey),
              const SizedBox(width: 4),
              Text(fmt.format(event.startsAt), style: const TextStyle(color: Colors.grey, fontSize: 12)),
            ]),
            if (event.venueName != null) ...[
              const SizedBox(height: 4),
              Row(children: [
                const Icon(Icons.location_on_outlined, size: 13, color: Colors.grey),
                const SizedBox(width: 4),
                Expanded(child: Text(event.venueName!, style: const TextStyle(color: Colors.grey, fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis)),
              ]),
            ],
            const SizedBox(height: 8),
            Row(children: [
              Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: event.isFree ? Colors.green.shade50 : AppTheme.accent.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)),
                child: Text(event.isFree ? 'FREE' : (event.priceLabel ?? 'Paid'),
                  style: TextStyle(color: event.isFree ? Colors.green : AppTheme.accent, fontSize: 11, fontWeight: FontWeight.w700))),
              const SizedBox(width: 8),
              Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(6)),
                child: Text(event.category.toUpperCase(), style: const TextStyle(color: Colors.grey, fontSize: 10, fontWeight: FontWeight.w600))),
            ]),
          ]))),
        ]),
      ),
    );
  }
}
