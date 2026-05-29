import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/place.dart';
import '../../../core/repositories/place_repository.dart';
import '../places/screens/home_screen.dart';

final searchQueryProvider = StateProvider<String>((ref) => '');
final searchResultsProvider = FutureProvider.family<List<Place>, String>((ref, q) async {
  if (q.isEmpty) return [];
  return ref.read(placeRepoProvider).getPlaces(query: q);
});

class SearchScreen extends ConsumerWidget {
  const SearchScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = ref.watch(searchQueryProvider);
    final resultsAsync = ref.watch(searchResultsProvider(query));
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Search places...', border: InputBorder.none, filled: false),
          onChanged: (v) => ref.read(searchQueryProvider.notifier).state = v,
        ),
        actions: [
          if (query.isNotEmpty)
            IconButton(icon: const Icon(Icons.clear), onPressed: () => ref.read(searchQueryProvider.notifier).state = ''),
        ],
      ),
      body: query.isEmpty
        ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.search, size: 80, color: Colors.grey),
            const SizedBox(height: 16),
            Text('Search for restaurants, cafes, lounges...', style: TextStyle(color: Colors.grey.shade600)),
          ]))
        : resultsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error: $e')),
            data: (places) => places.isEmpty
              ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.search_off, size: 64, color: Colors.grey),
                  const SizedBox(height: 12),
                  Text('No results for "$query"', style: const TextStyle(color: Colors.grey)),
                ]))
              : ListView(padding: const EdgeInsets.all(16), children: places.map((p) => PlaceCard(place: p)).toList()),
          ),
    );
  }
}
