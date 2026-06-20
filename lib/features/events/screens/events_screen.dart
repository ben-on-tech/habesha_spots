import 'package:flutter/material.dart';
import '../../../core/utils/error_messages.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../app/theme.dart';
import '../../../core/models/event.dart';
import '../../../core/repositories/event_repository.dart';
import '../../../core/utils/constants.dart';
import '../../../core/utils/auth_guard.dart';

final eventCategoryProvider  = StateProvider<String>((ref) => 'all');
final eventDateFilterProvider = StateProvider<String>((ref) => 'upcoming');

final eventsProvider = FutureProvider.autoDispose.family<List<Event>, String>((ref, filterKey) async {
  final parts      = filterKey.split('|');
  final category   = parts[0];
  final dateFilter = parts[1];

  final now = DateTime.now();
  DateTime? from;
  DateTime? to;

  switch (dateFilter) {
    case 'today':
      from = DateTime(now.year, now.month, now.day);
      to   = DateTime(now.year, now.month, now.day, 23, 59, 59);
      break;
    case 'tomorrow':
      final tomorrow = now.add(const Duration(days: 1));
      from = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
      to   = DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 23, 59, 59);
      break;
    case 'week':
      from = now;
      to   = now.add(const Duration(days: 7));
      break;
    case 'weekend':
      final daysUntilSat = (6 - now.weekday) % 7;
      final sat = now.add(Duration(days: daysUntilSat == 0 ? 7 : daysUntilSat));
      final sun = sat.add(const Duration(days: 1));
      from = DateTime(sat.year, sat.month, sat.day);
      to   = DateTime(sun.year, sun.month, sun.day, 23, 59, 59);
      break;
    default:
      from = now;
      break;
  }

  return ref.read(eventRepoProvider).getFilteredEvents(
    category: category == 'all' ? null : category,
    from: from,
    to: to,
  );
});

class EventsScreen extends ConsumerWidget {
  const EventsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final category    = ref.watch(eventCategoryProvider);
    final dateFilter  = ref.watch(eventDateFilterProvider);
    final filterKey   = '$category|$dateFilter';
    final eventsAsync = ref.watch(eventsProvider(filterKey));

    return Scaffold(
      appBar: AppBar(title: const Text('Events')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () { if (ensureSignedIn(context, action: 'post an event')) context.push('/event/create'); },
        backgroundColor: AppTheme.primary,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('Post Event', style: TextStyle(color: Colors.white)),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(eventsProvider(filterKey)),
        child: CustomScrollView(slivers: [

          // ── Date filter chips ──────────────────────────
          SliverToBoxAdapter(child: SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              children: [
                _DateChip(value: 'upcoming', label: '🗓️ Upcoming', current: dateFilter, ref: ref),
                const SizedBox(width: 8),
                _DateChip(value: 'today',    label: '⚡ Today',     current: dateFilter, ref: ref),
                const SizedBox(width: 8),
                _DateChip(value: 'tomorrow', label: '🌅 Tomorrow',  current: dateFilter, ref: ref),
                const SizedBox(width: 8),
                _DateChip(value: 'week',     label: '📅 This Week', current: dateFilter, ref: ref),
                const SizedBox(width: 8),
                _DateChip(value: 'weekend',  label: '🎉 Weekend',   current: dateFilter, ref: ref),
              ],
            ),
          )),

          // ── Category chips ─────────────────────────────
          SliverToBoxAdapter(child: SizedBox(
            height: 52,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: AppConstants.eventCategories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final cat = AppConstants.eventCategories[i];
                final sel = category == cat['value'];
                return FilterChip(
                  selected: sel,
                  label: Text('${cat['emoji']} ${cat['label']}'),
                  onSelected: (_) => ref.read(eventCategoryProvider.notifier).state = cat['value']!,
                  selectedColor: AppTheme.primary,
                  labelStyle: TextStyle(
                    color: sel ? Colors.white : null,
                    fontWeight: sel ? FontWeight.w600 : null),
                );
              },
            ),
          )),

          // ── Events list ────────────────────────────────
          eventsAsync.when(
            loading: () => const SliverToBoxAdapter(
              child: Center(child: Padding(
                padding: EdgeInsets.all(64),
                child: CircularProgressIndicator()))),
            error: (e, _) => SliverToBoxAdapter(
              child: Center(child: Text(friendlyError(e, fallback: "Couldn't load events. Pull down to refresh.")))),
            data: (events) => events.isEmpty
              ? SliverToBoxAdapter(child: Center(child: Padding(
                  padding: const EdgeInsets.all(64),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.event_busy, size: 64, color: Colors.grey),
                    const SizedBox(height: 16),
                    Text(_emptyMessage(dateFilter),
                      style: const TextStyle(color: Colors.grey, fontSize: 16),
                      textAlign: TextAlign.center),
                  ]))))
              : SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                  sliver: SliverList(delegate: SliverChildBuilderDelegate(
                    (_, i) => EventCard(event: events[i]),
                    childCount: events.length))),
          ),
        ]),
      ),
    );
  }

  String _emptyMessage(String filter) {
    switch (filter) {
      case 'today':    return 'No events today';
      case 'tomorrow': return 'No events tomorrow';
      case 'week':     return 'No events this week';
      case 'weekend':  return 'No events this weekend';
      default:         return 'No upcoming events';
    }
  }
}

class _DateChip extends StatelessWidget {
  final String value, label, current;
  final WidgetRef ref;
  const _DateChip({required this.value, required this.label, required this.current, required this.ref});

  @override
  Widget build(BuildContext context) {
    final selected = current == value;
    return FilterChip(
      selected: selected,
      label: Text(label),
      onSelected: (_) => ref.read(eventDateFilterProvider.notifier).state = value,
      selectedColor: AppTheme.accent,
      labelStyle: TextStyle(
        color: selected ? Colors.white : null,
        fontWeight: selected ? FontWeight.w600 : null),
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
      child: Card(
        margin: const EdgeInsets.only(bottom: 16),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Date block
          Container(
            width: 72,
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: const BoxDecoration(
              color: AppTheme.primary,
              borderRadius: BorderRadius.horizontal(left: Radius.circular(16))),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(DateFormat('MMM').format(event.startsAt).toUpperCase(),
                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
              Text(DateFormat('d').format(event.startsAt),
                style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800, height: 1.1)),
            ])),

          Expanded(child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(event.title,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 6),
              Row(children: [
                const Icon(Icons.access_time, size: 13, color: Colors.grey),
                const SizedBox(width: 4),
                Text(fmt.format(event.startsAt),
                  style: const TextStyle(color: Colors.grey, fontSize: 12)),
              ]),
              const SizedBox(height: 4),
Row(children: [
  const Icon(Icons.location_on_outlined, size: 13, color: Colors.grey),
  const SizedBox(width: 4),
  Expanded(child: Text(
    [if (event.venueName != null) event.venueName!, if (event.address != null) event.address!, if (event.city.isNotEmpty) event.city].join(', '),
    style: const TextStyle(color: Colors.grey, fontSize: 12),
    maxLines: 1, overflow: TextOverflow.ellipsis)),
]),
              const SizedBox(height: 8),
              Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: event.isFree ? Colors.green.shade50 : AppTheme.accent.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6)),
                  child: Text(
                    event.isFree ? 'FREE' : (event.priceLabel ?? 'Paid'),
                    style: TextStyle(
                      color: event.isFree ? Colors.green : AppTheme.accent,
                      fontSize: 11, fontWeight: FontWeight.w700))),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(6)),
                  child: Text(event.category.toUpperCase(),
                    style: const TextStyle(color: Colors.grey, fontSize: 10, fontWeight: FontWeight.w600))),
              ]),
            ]),
          )),
        ]),
      ),
    );
  }
}