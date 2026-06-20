import 'package:flutter/material.dart';
import '../../../core/utils/error_messages.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/place.dart';
import '../../../core/models/event.dart';
import '../../../core/repositories/place_repository.dart';
import '../../../core/repositories/event_repository.dart';
import '../places/screens/home_screen.dart';
import '../events/screens/events_screen.dart';

final searchQueryProvider = StateProvider<String>((ref) => '');
final searchTabProvider   = StateProvider<int>((ref) => 0);

final searchPlacesProvider = FutureProvider.autoDispose.family<List<Place>, String>((ref, q) async {
  if (q.isEmpty) return [];
  return ref.read(placeRepoProvider).getPlaces(query: q);
});

final searchEventsProvider = FutureProvider.autoDispose.family<List<Event>, String>((ref, q) async {
  if (q.isEmpty) return [];
  return ref.read(eventRepoProvider).searchEvents(query: q);
});

class SearchScreen extends ConsumerWidget {
  const SearchScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query  = ref.watch(searchQueryProvider);
    final tabIdx = ref.watch(searchTabProvider);

    return DefaultTabController(
      length: 2,
      initialIndex: tabIdx,
      child: Scaffold(
        appBar: AppBar(
          title: TextField(
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'Search places & events...',
              border: InputBorder.none,
              filled: false,
            ),
            onChanged: (v) => ref.read(searchQueryProvider.notifier).state = v,
          ),
          actions: [
            if (query.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () => ref.read(searchQueryProvider.notifier).state = ''),
          ],
          bottom: TabBar(
            onTap: (i) => ref.read(searchTabProvider.notifier).state = i,
            tabs: const [
              Tab(text: 'Places'),
              Tab(text: 'Events'),
            ],
          ),
        ),
        body: query.isEmpty
          ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.search, size: 80, color: Colors.grey),
              const SizedBox(height: 16),
              Text('Search for places or events',
                style: TextStyle(color: Colors.grey.shade600)),
            ]))
          : TabBarView(children: [
              // ── Places tab ──────────────────────────────
              Consumer(builder: (_, ref, __) {
                final results = ref.watch(searchPlacesProvider(query));
                return results.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(child: Text(friendlyError(e, fallback: "Couldn't search right now. Please try again."))),
                  data: (places) => places.isEmpty
                    ? _EmptyResult('No places found for "$query"')
                    : ListView(
                        padding: const EdgeInsets.all(16),
                        children: places.map((p) => PlaceCard(place: p)).toList()),
                );
              }),

              // ── Events tab ──────────────────────────────
              Consumer(builder: (_, ref, __) {
                final results = ref.watch(searchEventsProvider(query));
                return results.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(child: Text(friendlyError(e, fallback: "Couldn't search right now. Please try again."))),
                  data: (events) => events.isEmpty
                    ? _EmptyResult('No events found for "$query"')
                    : ListView(
                        padding: const EdgeInsets.all(16),
                        children: events.map((e) => EventCard(event: e)).toList()),
                );
              }),
            ]),
      ),
    );
  }
}

class _EmptyResult extends StatelessWidget {
  final String message;
  const _EmptyResult(this.message);
  @override
  Widget build(BuildContext context) => Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
    const Icon(Icons.search_off, size: 64, color: Colors.grey),
    const SizedBox(height: 12),
    Text(message, style: const TextStyle(color: Colors.grey)),
  ]));
}