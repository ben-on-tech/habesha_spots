import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../core/utils/error_messages.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:share_plus/share_plus.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:url_launcher/url_launcher.dart';
import '../../../app/theme.dart';
import '../../../core/models/place.dart';
import '../../../core/models/review.dart';
import '../../../core/repositories/claim_repository.dart';
import '../../../core/repositories/place_repository.dart';
import '../../../core/supabase_client.dart';
import '../../../core/utils/maps_launcher.dart';
import '../../../core/utils/auth_guard.dart';
import '../../../core/widgets/bookmark_button.dart';
import '../../../core/widgets/category_marker.dart';
import '../../../core/widgets/report_button.dart';
import 'home_screen.dart';

final placeDetailProvider = FutureProvider.autoDispose.family<Place, String>((ref, id) async {
  return ref.read(placeRepoProvider).getById(id);
});
final reviewsProvider = FutureProvider.autoDispose.family<List<Review>, String>((ref, placeId) async {
  return ref.read(placeRepoProvider).getReviews(placeId);
});
final myReviewProvider = FutureProvider.autoDispose.family<Review?, String>((ref, placeId) async {
  return ref.read(placeRepoProvider).getMyReview(placeId);
});
final placePhotosProvider = FutureProvider.autoDispose.family<List<Map<String,dynamic>>, String>((ref, placeId) async {
  return ref.read(placeRepoProvider).getPlacePhotos(placeId);
});

class PlaceDetailScreen extends ConsumerWidget {
  final String placeId;
  const PlaceDetailScreen({super.key, required this.placeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final placeAsync = ref.watch(placeDetailProvider(placeId));
    return placeAsync.when(
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(body: Center(child: Text(friendlyError(e, fallback: "Couldn't load this place. Please try again.")))),
      data: (place) => _PlaceDetailView(place: place),
    );
  }
}

class _PlaceDetailView extends ConsumerWidget {
  final Place place;
  const _PlaceDetailView({required this.place});

  bool _canEdit(Place place) {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return false;
    if (place.claimedBy != null) return place.claimedBy == uid;
    return place.ownerId == uid;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviewsAsync = ref.watch(reviewsProvider(place.id));
    ref.watch(myReviewProvider(place.id));
    final uid = supabase.auth.currentUser?.id;

    return Scaffold(
      body: CustomScrollView(slivers: [
        SliverAppBar(
          expandedHeight: 260,
          pinned: true,
          actions: [
            IconButton(
              icon: const Icon(Icons.share_outlined, color: Colors.white),
              onPressed: () => Share.share(
                '🏪 ${place.name}\n\n'
                '${place.category} • ${place.city}\n'
                '${place.address != null ? '📍 ${place.address}\n' : ''}'
                '⭐ ${place.avgRating?.toStringAsFixed(1) ?? '0.0'} (${place.reviewCount} reviews)\n'
                '\nFound on DSpot — discover where you at.',
              ),
            ),
            ReportButton(placeId: place.id, color: Colors.white),
            BookmarkButton(placeId: place.id, color: Colors.white),
            if (_canEdit(place))
              IconButton(
                icon: const Icon(Icons.edit_outlined, color: Colors.white),
                onPressed: () => context.push('/place/${place.id}/edit'),
              ),
          ],
          flexibleSpace: FlexibleSpaceBar(
            background: place.coverImageUrl != null
              ? CachedNetworkImage(imageUrl: place.coverImageUrl!, fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => Container(color: Colors.grey.shade300,
                    child: const Icon(Icons.storefront, size: 80, color: Colors.grey)))
              : Container(color: Colors.grey.shade300,
                  child: const Icon(Icons.storefront, size: 80, color: Colors.grey)),
          ),
        ),

        SliverToBoxAdapter(child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [

            // Name + status. The status badge only shows when NOT approved
            // (e.g. an owner viewing their own pending listing) — an approved
            // place is implied by simply being visible.
            Row(children: [
              Expanded(child: Text(place.name,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800))),
              if (place.status != 'approved')
                Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(8)),
                  child: Text(place.status.toUpperCase(), style: const TextStyle(
                    color: Colors.orange,
                    fontSize: 11, fontWeight: FontWeight.w700))),
            ]),
            const SizedBox(height: 8),

            // Rating
            Row(children: [
              RatingBarIndicator(rating: (place.avgRating ?? 0).toDouble(), itemSize: 18,
                itemBuilder: (_, __) => const Icon(Icons.star, color: AppTheme.gold)),
              const SizedBox(width: 8),
              Expanded(child: Text(
                '${place.avgRating?.toStringAsFixed(1) ?? '0.0'} (${place.reviewCount} reviews)',
                style: const TextStyle(fontWeight: FontWeight.w600),
                overflow: TextOverflow.ellipsis)),
            ]),
            const SizedBox(height: 12),

            // Claimed badge or claim button
            if (place.claimedBy != null && place.claimedByProfile != null)
              _ClaimedBadge(profile: place.claimedByProfile!)
            else
              _ClaimButton(placeId: place.id),

            // Address
            if (place.address != null) ...[
              const SizedBox(height: 16),
              _InfoRow(Icons.location_on_outlined, place.address!),
            ],

            // Phone
            if (place.phone != null) ...[
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => launchUrl(Uri.parse('tel:${place.phone}')),
                child: _InfoRow(Icons.phone_outlined, place.phone!, color: AppTheme.primary)),
            ],

            // Website
            if (place.website != null) ...[
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => launchUrl(Uri.parse(place.website!)),
                child: _InfoRow(Icons.language_outlined, place.website!, color: AppTheme.primary)),
            ],

            // Description
            if (place.description != null) ...[
              const SizedBox(height: 20),
              Text('About', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(place.description!,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.6, color: Colors.grey.shade700)),
            ],

            // Map + coordinates
            if (place.lat != null && place.lng != null) ...[
              const SizedBox(height: 20),
              Text('Location', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  height: 180,
                  child: FlutterMap(
                    options: MapOptions(
                      initialCenter: LatLng(place.lat!, place.lng!),
                      initialZoom: 15,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: 'https://cartodb-basemaps-{s}.global.ssl.fastly.net/dark_all/{z}/{x}/{y}.png',
                        subdomains: const ['a', 'b', 'c', 'd'],
                        userAgentPackageName: 'com.example.habesha_spots',
                      ),
                      MarkerLayer(markers: [
                        Marker(
                          point: LatLng(place.lat!, place.lng!),
                          width: 48, height: 48,
                          child: CategoryMarker(category: place.category, size: 48),
                        ),
                      ]),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => openDirections(place.lat!, place.lng!),
                  icon: const Icon(Icons.directions_outlined, color: Colors.white),
                  label: const Text('Get directions'),
                ),
              ),
              const SizedBox(height: 8),
              // Coordinates row — tap to copy
              GestureDetector(
                onTap: () {
                  final coords = '${place.lat!.toStringAsFixed(6)}, ${place.lng!.toStringAsFixed(6)}';
                  Clipboard.setData(ClipboardData(text: coords));
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('📋 Coordinates copied! Paste in Google Maps'),
                    backgroundColor: AppTheme.primary));
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade300)),
                  child: Row(children: [
                    const Icon(Icons.my_location, size: 16, color: Colors.grey),
                    const SizedBox(width: 8),
                    Expanded(child: Text(
                      '${place.lat!.toStringAsFixed(6)}, ${place.lng!.toStringAsFixed(6)}',
                      style: const TextStyle(color: Colors.grey, fontSize: 13))),
                    const Icon(Icons.copy_outlined, size: 16, color: Colors.grey),
                  ]),
                ),
              ),
            ],

            const SizedBox(height: 24),
            _PhotoGallery(place: place),
            const SizedBox(height: 24),

            // Reviews header
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Expanded(child: Text('Reviews',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
              TextButton.icon(
                onPressed: () => _showReviewSheet(context, ref),
                icon: const Icon(Icons.rate_review_outlined, size: 18),
                label: const Text('Write Review'),
              ),
            ]),
          ]),
        )),

        // Reviews list
        reviewsAsync.when(
          loading: () => const SliverToBoxAdapter(child: Center(child: Padding(
            padding: EdgeInsets.all(32), child: CircularProgressIndicator()))),
          error: (e, _) => SliverToBoxAdapter(child: Center(child: Padding(padding: const EdgeInsets.all(20), child: Text(friendlyError(e, fallback: "Couldn't load reviews."))))),
          data: (reviews) {
            final seen = <String>{};
            final unique = reviews.where((r) => seen.add(r.id)).toList();
            return unique.isEmpty
              ? const SliverToBoxAdapter(child: Center(child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('No reviews yet. Be the first!',
                    style: TextStyle(color: Colors.grey)))))
              : SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                  sliver: SliverList(delegate: SliverChildBuilderDelegate(
                    (ctx, i) => _ReviewTile(review: unique[i], currentUserId: uid),
                    childCount: unique.length,
                  )),
                );
          },
        ),
      ]),
    );
  }

  void _showReviewSheet(BuildContext context, WidgetRef ref) {
    if (!ensureSignedIn(context, action: 'write a review')) return;
    int rating = 5;
    final body = TextEditingController();
    XFile? photo;
    String? photoUrl;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, ss) => Padding(
          padding: EdgeInsets.fromLTRB(24, 24, 24, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Your Review',
              style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            Center(child: RatingBar.builder(
              initialRating: rating.toDouble(),
              itemBuilder: (_, __) => const Icon(Icons.star, color: AppTheme.gold),
              onRatingUpdate: (r) => ss(() => rating = r.toInt()),
            )),
            const SizedBox(height: 16),
            TextField(controller: body, maxLines: 3,
              decoration: const InputDecoration(hintText: 'Share your experience...')),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () async {
                final f = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 80);
                if (f != null) ss(() => photo = f);
              },
              child: Container(
                height: photo != null ? 140 : 52,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade300)),
                child: photo != null
                  ? Stack(children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(photo!.path, height: 140,
                          width: double.infinity, fit: BoxFit.cover)),
                      Positioned(top: 6, right: 6, child: GestureDetector(
                        onTap: () => ss(() => photo = null),
                        child: Container(
                          decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                          padding: const EdgeInsets.all(4),
                          child: const Icon(Icons.close, color: Colors.white, size: 14)),
                      )),
                    ])
                  : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.add_photo_alternate_outlined, color: Colors.grey),
                      const SizedBox(width: 8),
                      Text('Add a photo (optional)',
                        style: TextStyle(color: Colors.grey.shade600)),
                    ]),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () async {
                try {
                  if (photo != null) {
                    final bytes = await photo!.readAsBytes();
                    photoUrl = await ref.read(placeRepoProvider).uploadReviewPhoto(place.id, bytes);
                  }
                  await ref.read(placeRepoProvider).upsertReview(
                    place.id, rating,
                    body.text.isEmpty ? null : body.text,
                    photoUrl: photoUrl,
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  ref.invalidate(reviewsProvider(place.id));
                  ref.invalidate(placeDetailProvider(place.id));
                  ref.invalidate(placesProvider);
                  ref.invalidate(featuredPlacesProvider);
                } catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text(friendlyError(e)), backgroundColor: Colors.red));
                  }
                }
              },
              child: const Text('Submit Review'),
            ),
          ]),
        ),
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
    final name   = review.userProfile?['display_name'] ?? 'User';
    final avatar = review.userProfile?['avatar_url'];
    return Card(margin: const EdgeInsets.only(bottom: 12), child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(radius: 18,
            backgroundImage: avatar != null ? NetworkImage(avatar) : null,
            child: avatar == null ? Text(name[0].toUpperCase()) : null),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(timeago.format(review.createdAt),
              style: const TextStyle(color: Colors.grey, fontSize: 12)),
          ])),
          ReportButton(reviewId: review.id),
          RatingBarIndicator(rating: review.rating.toDouble(), itemSize: 14,
            itemBuilder: (_, __) => const Icon(Icons.star, color: AppTheme.gold)),
        ]),
        if (review.body != null) ...[
          const SizedBox(height: 8),
          Text(review.body!,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.5)),
        ],
        if (review.photoUrl != null) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.network(review.photoUrl!, height: 180,
              width: double.infinity, fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink())),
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
    final name   = profile['display_name'] ?? 'Owner';
    final avatar = profile['avatar_url'];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.3))),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.verified, color: AppTheme.primary, size: 18),
        const SizedBox(width: 8),
        CircleAvatar(radius: 14,
          backgroundImage: avatar != null ? NetworkImage(avatar) : null,
          child: avatar == null ? Text(name[0].toUpperCase(),
            style: const TextStyle(fontSize: 12)) : null),
        const SizedBox(width: 8),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Official Owner',
            style: TextStyle(color: AppTheme.primary, fontSize: 11, fontWeight: FontWeight.w600)),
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
    if (!ensureSignedIn(context, action: 'claim this place')) return;
    final uid = supabase.auth.currentUser!.id;
    final profileData = await supabase.from('profiles').select('role').eq('id', uid).single();
    final role = profileData['role'];
    if (!mounted) return;
    if (role != 'business_owner' && role != 'admin') {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Only business owners can claim a place. Change your role in Profile.'),
        backgroundColor: Colors.orange));
      return;
    }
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
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('✅ Claim submitted! We will review and notify you.'),
        backgroundColor: AppTheme.primary));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyError(e)), backgroundColor: Colors.red));
      }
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
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Submit')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: _loading ? null : _submit,
    icon: _loading
      ? const SizedBox(width: 14, height: 14,
          child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primary))
      : const Icon(Icons.verified_outlined, color: AppTheme.primary),
    label: const Text('Claim this place', style: TextStyle(color: AppTheme.primary)),
    style: OutlinedButton.styleFrom(side: const BorderSide(color: AppTheme.primary)),
  );
}

class _PhotoGallery extends ConsumerWidget {
  final Place place;
  const _PhotoGallery({required this.place});

  // Categories that get a dedicated "Menu" section (à la Google Maps).
  static const _foodCategories = {'food', 'cafe', 'lounge', 'club', 'bar'};

  bool _canEdit() {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return false;
    if (place.claimedBy != null) return place.claimedBy == uid;
    return place.ownerId == uid;
  }

  Future<void> _uploadPhoto(BuildContext context, WidgetRef ref, String category) async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (f == null) return;
    try {
      final bytes = await f.readAsBytes();
      final url = await ref.read(placeRepoProvider).uploadCoverBytes(place.id, bytes);
      await ref.read(placeRepoProvider).addPlacePhoto(place.id, url, category: category);
      ref.invalidate(placePhotosProvider(place.id));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✅ Photo added!'), backgroundColor: AppTheme.primary));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyError(e)), backgroundColor: Colors.red));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photosAsync = ref.watch(placePhotosProvider(place.id));
    final canEdit = _canEdit();
    final isFood = _foodCategories.contains(place.category);

    return photosAsync.when(
      loading: () => const SizedBox(height: 100, child: Center(child: CircularProgressIndicator())),
      error: (e, _) => Text(friendlyError(e, fallback: "Couldn't load photos.")),
      data: (photos) {
        final menu = photos.where((p) => (p['category'] ?? 'highlight') == 'menu').toList();
        final highlights = photos.where((p) => (p['category'] ?? 'highlight') != 'menu').toList();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (isFood) ...[
            _PhotoSection(
              title: 'Menu', icon: Icons.restaurant_menu_outlined,
              photos: menu, canEdit: canEdit, place: place,
              emptyLabel: 'No menu photos yet',
              onAdd: () => _uploadPhoto(context, ref, 'menu'),
              onDelete: (id) async {
                await ref.read(placeRepoProvider).deletePhoto(id);
                ref.invalidate(placePhotosProvider(place.id));
              },
            ),
            const SizedBox(height: 20),
          ],
          _PhotoSection(
            title: 'Highlights', icon: Icons.photo_library_outlined,
            photos: highlights, canEdit: canEdit, place: place,
            emptyLabel: 'No photos yet',
            onAdd: () => _uploadPhoto(context, ref, 'highlight'),
            onDelete: (id) async {
              await ref.read(placeRepoProvider).deletePhoto(id);
              ref.invalidate(placePhotosProvider(place.id));
            },
          ),
        ]);
      },
    );
  }
}

class _PhotoSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Map<String, dynamic>> photos;
  final bool canEdit;
  final Place place;
  final String emptyLabel;
  final VoidCallback onAdd;
  final Future<void> Function(String photoId) onDelete;
  const _PhotoSection({
    required this.title, required this.icon, required this.photos,
    required this.canEdit, required this.place, required this.emptyLabel,
    required this.onAdd, required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Row(children: [
          Icon(icon, size: 18, color: AppTheme.primary),
          const SizedBox(width: 6),
          Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        ]),
        if (canEdit) TextButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
          label: const Text('Add'),
        ),
      ]),
      const SizedBox(height: 8),
      photos.isEmpty
        ? Container(height: 100, alignment: Alignment.center,
            decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(12)),
            child: Text(emptyLabel, style: const TextStyle(color: Colors.grey)))
        : SizedBox(
            height: 120,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: photos.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) => Stack(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(photos[i]['url'], width: 120, height: 120,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(width: 120, height: 120,
                      color: Colors.grey.shade200,
                      child: const Icon(Icons.broken_image, color: Colors.grey)))),
                if (canEdit) Positioned(
                  top: 4, right: 4,
                  child: GestureDetector(
                    onTap: () => onDelete(photos[i]['id']),
                    child: Container(
                      decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                      padding: const EdgeInsets.all(4),
                      child: const Icon(Icons.close, color: Colors.white, size: 14)))),
              ]),
            )),
    ]);
  }
}