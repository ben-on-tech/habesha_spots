import 'package:flutter/material.dart';
import '../../../core/utils/error_messages.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme.dart';
import '../../../core/supabase_client.dart';

final myReviewsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final uid = supabase.auth.currentUser!.id;
  final data = await supabase
      .from('reviews')
      .select('*, places(id, name, cover_image_url)')
      .eq('user_id', uid)
      .order('created_at', ascending: false);
  return List<Map<String, dynamic>>.from(data);
});

class MyReviewsScreen extends ConsumerWidget {
  const MyReviewsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviewsAsync = ref.watch(myReviewsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('My Reviews')),
      body: reviewsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(friendlyError(e, fallback: "Couldn't load your reviews. Pull down to refresh."))),
        data: (reviews) => reviews.isEmpty
          ? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.rate_review_outlined, size: 64, color: Colors.grey),
              SizedBox(height: 16),
              Text('You have not reviewed anything yet.', style: TextStyle(color: Colors.grey)),
            ]))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: reviews.length,
              itemBuilder: (_, i) => _ReviewTile(review: reviews[i]),
            ),
      ),
    );
  }
}

class _ReviewTile extends StatelessWidget {
  final Map<String, dynamic> review;
  const _ReviewTile({required this.review});

  @override
  Widget build(BuildContext context) {
    final place = review['places'];
    final placeName = place?['name'] ?? 'Unknown Place';
    final placeCover = place?['cover_image_url'];
    final placeId = place?['id'];
    final rating = review['rating'] as int;
    final body = review['body'] as String?;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: placeCover != null
            ? Image.network(placeCover, width: 56, height: 56, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(width: 56, height: 56, color: Colors.grey.shade200,
                  child: const Icon(Icons.storefront, color: Colors.grey)))
            : Container(width: 56, height: 56, color: Colors.grey.shade200,
                child: const Icon(Icons.storefront, color: Colors.grey)),
        ),
        title: Text(placeName, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 4),
          Row(children: List.generate(5, (i) => Icon(
            Icons.star, size: 14,
            color: i < rating ? AppTheme.gold : Colors.grey.shade300))),
          if (body != null) ...[
            const SizedBox(height: 4),
            Text(body, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
          ],
        ]),
        trailing: const Icon(Icons.chevron_right, color: Colors.grey),
        onTap: placeId != null ? () => context.push('/place/$placeId') : null,
      ),
    );
  }
}