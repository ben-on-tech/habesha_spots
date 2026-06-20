import 'package:flutter/material.dart';
import '../../../core/utils/error_messages.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme.dart';
import '../../../core/models/place.dart';
import '../../../core/repositories/place_repository.dart';

final myListingsProvider = FutureProvider.autoDispose<List<Place>>((ref) async {
  return ref.read(placeRepoProvider).getMyPlaces();
});

class MyListingsScreen extends ConsumerWidget {
  const MyListingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listingsAsync = ref.watch(myListingsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('My Listings')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/place/create'),
        backgroundColor: AppTheme.primary,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('Add Place', style: TextStyle(color: Colors.white)),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(myListingsProvider),
        child: listingsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text(friendlyError(e, fallback: "Couldn't load your listings. Pull down to refresh."))),
          data: (places) => places.isEmpty
            ? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.storefront_outlined, size: 64, color: Colors.grey),
                SizedBox(height: 16),
                Text('You have no listings yet.', style: TextStyle(color: Colors.grey)),
                SizedBox(height: 8),
                Text('Tap + to add your first place.', style: TextStyle(color: Colors.grey, fontSize: 13)),
              ]))
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: places.length,
                itemBuilder: (_, i) => _ListingTile(place: places[i]),
              ),
        ),
      ),
    );
  }
}

class _ListingTile extends StatelessWidget {
  final Place place;
  const _ListingTile({required this.place});

  @override
  Widget build(BuildContext context) {
    final statusColor = switch (place.status) {
      'approved' => Colors.green,
      'rejected' => Colors.red,
      _ => Colors.orange,
    };
    final statusLabel = switch (place.status) {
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
          child: place.coverImageUrl != null
            ? Image.network(place.coverImageUrl!, width: 60, height: 60, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(width: 60, height: 60, color: Colors.grey.shade200,
                  child: const Icon(Icons.storefront, color: Colors.grey)))
            : Container(width: 60, height: 60, color: Colors.grey.shade200,
                child: const Icon(Icons.storefront, color: Colors.grey)),
        ),
        title: Text(place.name, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 4),
          Text(place.category, style: const TextStyle(color: Colors.grey, fontSize: 12)),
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
        onTap: () => context.push('/place/${place.id}'),
      ),
    );
  }
}