import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:url_launcher/url_launcher.dart';
import '../../../app/theme.dart';
import '../../../core/models/place.dart';
import '../../../core/models/review.dart';
import '../../../core/repositories/place_repository.dart';
import '../../../core/supabase_client.dart';
import '../../../core/repositories/claim_repository.dart';

final placeDetailProvider = FutureProvider.family<Place, String>((ref, id) async {
  return ref.read(placeRepoProvider).getById(id);
});
final reviewsProvider = FutureProvider.family<List<Review>, String>((ref, placeId) async {
  return ref.read(placeRepoProvider).getReviews(placeId);
});
final myReviewProvider = FutureProvider.family<Review?, String>((ref, placeId) async {
  return ref.read(placeRepoProvider).getMyReview(placeId);
});

class PlaceDetailScreen extends ConsumerWidget {
  final String placeId;
  const PlaceDetailScreen({super.key, required this.placeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final placeAsync = ref.watch(placeDetailProvider(placeId));
    return placeAsync.when(
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(body: Center(child: Text('Error: $e'))),
      data: (place) => _PlaceDetailView(place: place),
    );
  }
}

class _PlaceDetailView extends ConsumerWidget {
  final Place place;
  const _PlaceDetailView({required this.place});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviewsAsync = ref.watch(reviewsProvider(place.id));
    final myReviewAsync = ref.watch(myReviewProvider(place.id));
    final uid = supabase.auth.currentUser?.id;

    return Scaffold(
      body: CustomScrollView(slivers: [
        SliverAppBar(
          expandedHeight: 260,
          pinned: true,
          flexibleSpace: FlexibleSpaceBar(
            background: place.coverImageUrl != null
              ? CachedNetworkImage(imageUrl: place.coverImageUrl!, fit: BoxFit.cover)
              : Container(color: Colors.grey.shade300, child: const Icon(Icons.storefront, size: 80, color: Colors.grey)),
          ),
        ),

        SliverToBoxAdapter(child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(place.name, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800))),
              Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: place.status == 'approved' ? Colors.green.shade50 : Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8)),
                child: Text(place.status.toUpperCase(), style: TextStyle(
                  color: place.status == 'approved' ? Colors.green : Colors.orange,
                  fontSize: 11, fontWeight: FontWeight.w700))),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              RatingBarIndicator(rating: (place.avgRating ?? 0).toDouble(), itemSize: 18, itemBuilder: (_, __) => const Icon(Icons.star, color: AppTheme.gold)),
              const SizedBox(width: 8),
              Expanded(child: Text('${place.avgRating?.toStringAsFixed(1) ?? '0.0'} (${place.reviewCount} reviews)',
                style: const TextStyle(fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis)),
            ]),
            const SizedBox(height: 12),
              if (place.claimedBy != null && place.claimedByProfile != null)
                _ClaimedBadge(profile: place.claimedByProfile!)
              else
                _ClaimButton(placeId: place.id),
            if (place.address != null) ...[
              const SizedBox(height: 16),
              _InfoRow(Icons.location_on_outlined, place.address!),
            ],
            if (place.phone != null) ...[
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => launchUrl(Uri.parse('tel:${place.phone}')),
                child: _InfoRow(Icons.phone_outlined, place.phone!, color: AppTheme.primary),
              ),
            ],
            if (place.website != null) ...[
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => launchUrl(Uri.parse(place.website!)),
                child: _InfoRow(Icons.language_outlined, place.website!, color: AppTheme.primary),
              ),
            ],
            if (place.description != null) ...[
              const SizedBox(height: 20),
              Text('About', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(place.description!, style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.6, color: Colors.grey.shade700)),
            ],

            const SizedBox(height: 24),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Expanded(child: Text('Reviews', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
              if (uid != null) TextButton.icon(
                onPressed: () => _showReviewSheet(context, ref),
                icon: const Icon(Icons.rate_review_outlined, size: 18),
                label: const Text('Write Review'),
              ),
            ]),
          ]),
        )),

        reviewsAsync.when(
          loading: () => const SliverToBoxAdapter(child: Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))),
          error: (e, _) => SliverToBoxAdapter(child: Text('Error: $e')),
          data: (reviews) => reviews.isEmpty
            ? const SliverToBoxAdapter(child: Center(child: Padding(
                padding: EdgeInsets.all(32),
                child: Text('No reviews yet. Be the first!', style: TextStyle(color: Colors.grey)))))
            : SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                sliver: SliverList(delegate: SliverChildBuilderDelegate(
                  (ctx, i) => _ReviewTile(review: reviews[i], currentUserId: uid),
                  childCount: reviews.length,
                )),
              ),
        ),
      ]),
    );
  }

  void _showReviewSheet(BuildContext context, WidgetRef ref) {
    int rating = 5;
    final body = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(24, 24, 24, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: StatefulBuilder(builder: (ctx, ss) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Your Review', style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          Center(child: RatingBar.builder(
            initialRating: rating.toDouble(),
            itemBuilder: (_, __) => const Icon(Icons.star, color: AppTheme.gold),
            onRatingUpdate: (r) => ss(() => rating = r.toInt()),
          )),
          const SizedBox(height: 16),
          TextField(controller: body, maxLines: 4, decoration: const InputDecoration(hintText: 'Share your experience...')),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () async {
              await ref.read(placeRepoProvider).upsertReview(place.id, rating, body.text.isEmpty ? null : body.text);
              if (ctx.mounted) Navigator.pop(ctx);
              ref.refresh(reviewsProvider(place.id));
              ref.refresh(placeDetailProvider(place.id));
            },
            child: const Text('Submit Review'),
          ),
        ])),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color? color;
  const _InfoRow(this.icon, this.text, {this.color});
  @override
  Widget build(BuildContext context) => Row(children: [
    Icon(icon, size: 18, color: color ?? Colors.grey),
    const SizedBox(width: 8),
    Expanded(child: Text(text, style: TextStyle(color: color ?? Colors.grey.shade700))),
  ]);
}

class _ReviewTile extends StatelessWidget {
  final Review review;
  final String? currentUserId;
  const _ReviewTile({required this.review, this.currentUserId});
  @override
  Widget build(BuildContext context) {
    final name = review.userProfile?['display_name'] ?? 'User';
    final avatar = review.userProfile?['avatar_url'];
    return Card(margin: const EdgeInsets.only(bottom: 12), child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(radius: 18, backgroundImage: avatar != null ? NetworkImage(avatar) : null,
            child: avatar == null ? Text(name[0].toUpperCase()) : null),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(timeago.format(review.createdAt), style: const TextStyle(color: Colors.grey, fontSize: 12)),
          ])),
          RatingBarIndicator(rating: review.rating.toDouble(), itemSize: 14, itemBuilder: (_, __) => const Icon(Icons.star, color: AppTheme.gold)),
        ]),
        if (review.body != null) ...[
          const SizedBox(height: 8),
          Text(review.body!, style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.5)),
        ],
      ]),
    ));
  }
}
class _ClaimedBadge extends StatelessWidget {
  final Map<String, dynamic> profile;
  const _ClaimedBadge({required this.profile});

  @override
  Widget build(BuildContext context) {
    final name = profile['display_name'] ?? 'Owner';
    final avatar = profile['avatar_url'];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.primary.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.primary.withOpacity(0.3)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.verified, color: AppTheme.primary, size: 18),
        const SizedBox(width: 8),
        CircleAvatar(radius: 14,
          backgroundImage: avatar != null ? NetworkImage(avatar) : null,
          child: avatar == null ? Text(name[0].toUpperCase(), style: const TextStyle(fontSize: 12)) : null),
        const SizedBox(width: 8),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Official Owner', style: TextStyle(color: AppTheme.primary, fontSize: 11, fontWeight: FontWeight.w600)),
          Text(name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
        ])),
      ]),
    );
  }
}

class _ClaimButton extends ConsumerStatefulWidget {
  final String placeId;
  const _ClaimButton({required this.placeId});
  @override
  ConsumerState<_ClaimButton> createState() => _ClaimButtonState();
}

class _ClaimButtonState extends ConsumerState<_ClaimButton> {
  bool _loading = false;

  Future<void> _submit() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return;

    final profileData = await supabase.from('profiles').select('role').eq('id', uid).single();
    final role = profileData['role'];
    if (role != 'business_owner' && role != 'admin') {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Only business owners can claim a place. Change your role in Profile.'),
        backgroundColor: Colors.orange));
      return;
    }

    // Check if already claimed
    final already = await ref.read(claimRepoProvider).hasExistingClaim(placeId: widget.placeId);
    if (already && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('You already have a pending claim for this place.'),
        backgroundColor: Colors.orange));
      return;
    }

    final message = await _showDialog();
    if (message == null || message.isEmpty) return;

    setState(() => _loading = true);
    try {
      await ref.read(claimRepoProvider).submitClaim(placeId: widget.placeId, message: message);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('✅ Claim submitted! We will review and notify you.'),
        backgroundColor: AppTheme.primary));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<String?> _showDialog() async {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Claim this place'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Describe your ownership — we will verify before approving.',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
          const SizedBox(height: 16),
          TextField(controller: ctrl, maxLines: 3,
            decoration: const InputDecoration(hintText: 'e.g. I am the owner, phone: 09...')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Submit')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: _loading ? null : _submit,
    icon: _loading
      ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primary))
      : const Icon(Icons.verified_outlined, color: AppTheme.primary),
    label: const Text('Claim this place', style: TextStyle(color: AppTheme.primary)),
    style: OutlinedButton.styleFrom(side: const BorderSide(color: AppTheme.primary)),
  );
}