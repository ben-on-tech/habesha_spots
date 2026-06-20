import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shimmer/shimmer.dart';
import '../../../app/theme.dart';
import '../../../core/models/place.dart';
import '../../../core/repositories/place_repository.dart';
import '../../../core/utils/constants.dart';
import '../../../core/utils/error_messages.dart';
import '../../../core/utils/auth_guard.dart';
import '../../notifications/notifications_screen.dart';

final selectedCategoryProvider = StateProvider<String>((ref) => 'all');

final placesProvider = FutureProvider.autoDispose.family<List<Place>, String>((ref, category) async {
  return ref.read(placeRepoProvider).getPlaces(category: category);
});

final featuredPlacesProvider = FutureProvider.autoDispose<List<Place>>((ref) async {
  return ref.read(placeRepoProvider).getFeaturedPlaces();
});

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(placesProvider);
      ref.invalidate(featuredPlacesProvider);
      ref.invalidate(unreadCountProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final category     = ref.watch(selectedCategoryProvider);
    final placesAsync  = ref.watch(placesProvider(category));
    final featuredAsync = ref.watch(featuredPlacesProvider);
    final countAsync   = ref.watch(unreadCountProvider);
    final unreadCount  = countAsync.value ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('DSpot', style: TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w800)),
          Text('Discover where you at', style: TextStyle(fontSize: 12, color: Colors.grey)),
        ]),
        actions: [
          IconButton(icon: const Icon(Icons.search), onPressed: () => context.go('/search')),
          // Notification bell with badge
          Stack(children: [
            IconButton(
              icon: const Icon(Icons.notifications_outlined),
              onPressed: () async {
                await context.push('/notifications');
                ref.invalidate(unreadCountProvider);
              },
            ),
            if (unreadCount > 0) Positioned(
              right: 6, top: 6,
              child: Container(
                width: 16, height: 16,
                decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                child: Center(child: Text('$unreadCount',
                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)))),
            ),
          ]),
          IconButton(
            tooltip: 'Near Me',
            icon: const Icon(Icons.pin_drop_outlined),
            onPressed: () => context.push('/nearby'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () { if (ensureSignedIn(context, action: 'add a place')) context.push('/place/create'); },
        backgroundColor: AppTheme.primary,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('Add Place', style: TextStyle(color: Colors.white)),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(placesProvider);
          ref.invalidate(featuredPlacesProvider);
          ref.invalidate(unreadCountProvider);
          await Future.delayed(const Duration(milliseconds: 800));
        },
        child: CustomScrollView(slivers: [

          // ── Featured / Trending ──────────────────────────
          SliverToBoxAdapter(child: featuredAsync.when(
            loading: () => _FeaturedShimmer(),
            error: (_, __) => const SizedBox.shrink(),
            data: (featured) => featured.isEmpty
              ? const SizedBox.shrink()
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                    child: Row(children: [
                      const Icon(Icons.local_fire_department, color: AppTheme.accent, size: 20),
                      const SizedBox(width: 6),
                      Text('Trending', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    ]),
                  ),
                  SizedBox(
                    height: 200,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: featured.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (_, i) => _FeaturedCard(place: featured[i]),
                    ),
                  ),
                  const SizedBox(height: 8),
                ]),
          )),

          // ── Category chips ───────────────────────────────
          SliverToBoxAdapter(child: SizedBox(
            height: 56,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: AppConstants.placeCategories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final cat = AppConstants.placeCategories[i];
                final selected = category == cat['value'];
                return FilterChip(
                  selected: selected,
                  label: Text('${cat['emoji']} ${cat['label']}'),
                  onSelected: (_) => ref.read(selectedCategoryProvider.notifier).state = cat['value']!,
                  selectedColor: AppTheme.primary,
                  labelStyle: TextStyle(color: selected ? Colors.white : null,
                    fontWeight: selected ? FontWeight.w600 : null),
                );
              },
            ),
          )),

          // ── Section label ────────────────────────────────
          SliverToBoxAdapter(child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text('All Places',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          )),

          // ── Places list ──────────────────────────────────
          placesAsync.when(
            loading: () => SliverList(delegate: SliverChildBuilderDelegate(
              (_, i) => _ShimmerCard(), childCount: 6)),
            error: (e, _) => SliverToBoxAdapter(child: Center(child: Padding(
              padding: const EdgeInsets.all(32),
              child: Text(friendlyError(e, fallback: "Couldn't load places. Pull down to refresh."))))),
            data: (places) => places.isEmpty
              ? SliverToBoxAdapter(child: Center(child: Padding(
                  padding: const EdgeInsets.all(64),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.location_off, size: 64, color: Colors.grey),
                    const SizedBox(height: 16),
                    Text('No places found',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.grey)),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () { if (ensureSignedIn(context, action: 'add a place')) context.push('/place/create'); },
                      child: const Text('Be the first to add one!')),
                  ]))))
              : SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                  sliver: SliverList(delegate: SliverChildBuilderDelegate(
                    (ctx, i) => PlaceCard(place: places[i]),
                    childCount: places.length,
                  )),
                ),
          ),
        ]),
      ),
    );
  }
}

// ── Featured card ────────────────────────────────────────────
class _FeaturedCard extends StatelessWidget {
  final Place place;
  const _FeaturedCard({required this.place});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.push('/place/${place.id}'),
      child: Container(
        width: 160,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 8, offset: const Offset(0, 4))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(children: [
            place.coverImageUrl != null
              ? CachedNetworkImage(imageUrl: place.coverImageUrl!, height: 200, width: 160, fit: BoxFit.cover,
                  placeholder: (_, __) => Container(color: Colors.grey.shade300),
                  errorWidget: (_, __, ___) => Container(color: Colors.grey.shade300,
                    child: const Icon(Icons.storefront, color: Colors.grey)))
              : Container(height: 200, width: 160, color: Colors.grey.shade300,
                  child: const Icon(Icons.storefront, size: 48, color: Colors.grey)),
            Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter, end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.black.withValues(alpha: 0.75)]),
            ))),
            Positioned(bottom: 0, left: 0, right: 0, child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(place.name,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14),
                  maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 4),
                Row(children: [
                  const Icon(Icons.star, color: AppTheme.gold, size: 13),
                  const SizedBox(width: 3),
                  Text(place.avgRating?.toStringAsFixed(1) ?? '0.0',
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                  const SizedBox(width: 4),
                  Text('(${place.reviewCount})',
                    style: const TextStyle(color: Colors.white70, fontSize: 11)),
                ]),
              ]),
            )),
            Positioned(top: 10, left: 10, child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
              child: Text(_catEmoji(place.category), style: const TextStyle(fontSize: 14)),
            )),
          ]),
        ),
      ),
    );
  }

  String _catEmoji(String cat) => AppConstants.placeCategories
    .firstWhere((c) => c['value'] == cat, orElse: () => {'emoji': '📌'})['emoji']!;
}

// ── Regular place card ───────────────────────────────────────
class PlaceCard extends StatelessWidget {
  final Place place;
  const PlaceCard({super.key, required this.place});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.push('/place/${place.id}'),
      child: Card(
        margin: const EdgeInsets.only(bottom: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            child: place.coverImageUrl != null
              ? CachedNetworkImage(imageUrl: place.coverImageUrl!, height: 180, width: double.infinity,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => _shimmerBox(180),
                  errorWidget: (_, __, ___) => _placeholderImage())
              : _placeholderImage(),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(place.name,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
                  maxLines: 1, overflow: TextOverflow.ellipsis)),
                Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8)),
                  child: Text(_catLabel(place.category),
                    style: const TextStyle(color: AppTheme.primary, fontSize: 11, fontWeight: FontWeight.w600))),
              ]),
              const SizedBox(height: 6),
              Row(children: [
                const Icon(Icons.location_on_outlined, size: 14, color: Colors.grey),
                const SizedBox(width: 4),
                Expanded(child: Text(
                  [if (place.address != null) place.address!, if (place.city.isNotEmpty) place.city].join(', '),
                  style: const TextStyle(color: Colors.grey, fontSize: 13),
                  maxLines: 1, overflow: TextOverflow.ellipsis)),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                RatingBarIndicator(rating: (place.avgRating ?? 0).toDouble(), itemSize: 16,
                  itemBuilder: (_, __) => const Icon(Icons.star, color: AppTheme.gold)),
                const SizedBox(width: 6),
                Text(place.avgRating?.toStringAsFixed(1) ?? '0.0',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(width: 4),
                Text('(${place.reviewCount})',
                  style: const TextStyle(color: Colors.grey, fontSize: 12)),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  String _catLabel(String cat) => AppConstants.placeCategories
    .firstWhere((c) => c['value'] == cat, orElse: () => {'label': cat})['label']!;
  Widget _placeholderImage() => Container(height: 180, color: Colors.grey.shade200,
    child: const Center(child: Icon(Icons.storefront, size: 48, color: Colors.grey)));
  Widget _shimmerBox(double h) => Container(height: h, color: Colors.grey.shade300);
}

// ── Featured shimmer ─────────────────────────────────────────
class _FeaturedShimmer extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
        child: Shimmer.fromColors(
          baseColor: Colors.grey.shade300, highlightColor: Colors.grey.shade100,
          child: Container(height: 20, width: 100,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8))),
        ),
      ),
      SizedBox(
        height: 200,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: 3,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (_, __) => Shimmer.fromColors(
            baseColor: Colors.grey.shade300, highlightColor: Colors.grey.shade100,
            child: Container(width: 160, height: 200,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16))),
          ),
        ),
      ),
    ]);
  }
}

// ── Regular shimmer card ─────────────────────────────────────
class _ShimmerCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Shimmer.fromColors(
        baseColor: Colors.grey.shade300, highlightColor: Colors.grey.shade100,
        child: Card(child: SizedBox(height: 260, child: Column(children: [
          Expanded(flex: 2, child: Container(color: Colors.white, width: double.infinity)),
          Expanded(child: Padding(padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(height: 16, width: double.infinity, color: Colors.white),
              const SizedBox(height: 8),
              Container(height: 12, width: 120, color: Colors.white),
            ]))),
        ]))),
      ),
    );
  }
}