import 'package:flutter/material.dart';
import '../../core/utils/error_messages.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme.dart';
import '../../core/repositories/claim_repository.dart';
import '../../core/repositories/report_repository.dart';
import 'package:go_router/go_router.dart';

final pendingClaimsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  return ref.read(claimRepoProvider).getPendingClaims();
});
final pendingPlacesProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  return ref.read(claimRepoProvider).getPendingPlaces();
});
final pendingEventsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  return ref.read(claimRepoProvider).getPendingEvents();
});
final pendingReportsProvider = FutureProvider.autoDispose<List<Map<String,dynamic>>>((ref) async {
  return ref.read(reportRepoProvider).getPendingReports();
});

class ClaimsScreen extends ConsumerStatefulWidget {
  const ClaimsScreen({super.key});
  @override
  ConsumerState<ClaimsScreen> createState() => _ClaimsScreenState();
}

class _ClaimsScreenState extends ConsumerState<ClaimsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _refreshAll() {
  ref.invalidate(pendingClaimsProvider);
  ref.invalidate(pendingPlacesProvider);
  ref.invalidate(pendingEventsProvider);
  ref.invalidate(pendingReportsProvider);
}

  @override
  Widget build(BuildContext context) {
    final claims = ref.watch(pendingClaimsProvider);
    final places = ref.watch(pendingPlacesProvider);
    final events = ref.watch(pendingEventsProvider);

    int claimCount  = claims.value?.length ?? 0;
    int placesCount = places.value?.length ?? 0;
    int eventsCount = events.value?.length ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Panel'),
        bottom: TabBar(
          controller: _tabs,
          tabs: [
            Tab(child: _TabLabel('Places', placesCount)),
            Tab(child: _TabLabel('Events', eventsCount)),
            Tab(child: _TabLabel('Claims', claimCount)),
            Tab(child: _TabLabel('Reports', ref.watch(pendingReportsProvider).value?.length ?? 0)),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          // ── Places tab ──────────────────────────────────
          places.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text(friendlyError(e, fallback: "Couldn't load this. Pull down to refresh."))),
            data: (list) => list.isEmpty
              ? const _EmptyState('No pending places', Icons.storefront_outlined)
              : RefreshIndicator(
    onRefresh: () async => _refreshAll(),
    child: ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: list.length,
      itemBuilder: (_, i) => _PlaceTile(
        place: list[i],
        onAction: _refreshAll,
      ),
    ),
  ),
          ),

          // ── Events tab ──────────────────────────────────
          events.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text(friendlyError(e, fallback: "Couldn't load this. Pull down to refresh."))),
            data: (list) => list.isEmpty
              ? const _EmptyState('No pending events', Icons.event_outlined)
              : RefreshIndicator(
    onRefresh: () async => _refreshAll(),
    child: ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: list.length,
      itemBuilder: (_, i) => _EventTile(
        event: list[i],
        onAction: _refreshAll,
      ),
    ),
  ),
          ),
          

          // ── Claims tab ──────────────────────────────────
          claims.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text(friendlyError(e, fallback: "Couldn't load this. Pull down to refresh."))),
            data: (list) => list.isEmpty
              ? const _EmptyState('No pending claims', Icons.verified_outlined)
              : RefreshIndicator(
    onRefresh: () async => _refreshAll(),
    child: ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: list.length,
      itemBuilder: (_, i) => _ClaimTile(
        claim: list[i],
        onAction: _refreshAll,
      ),
    ),
  ),
          ),
          // ── Reports tab ─────────────────────────────────
Consumer(builder: (_, ref, __) {
  final reports = ref.watch(pendingReportsProvider);
  return reports.when(
    loading: () => const Center(child: CircularProgressIndicator()),
    error: (e, _) => Center(child: Text(friendlyError(e, fallback: "Couldn't load this. Pull down to refresh."))),
    data: (list) => list.isEmpty
      ? const _EmptyState('No pending reports', Icons.flag_outlined)
     : RefreshIndicator(
    onRefresh: () async => _refreshAll(),
    child: ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: list.length,
      itemBuilder: (_, i) => _ReportTile(report: list[i], onAction: _refreshAll)),
  ),
  );
}),
        ],
      ),
    );
  }
}

// ── Tab label with badge ─────────────────────────────────────
class _TabLabel extends StatelessWidget {
  final String label;
  final int count;
  const _TabLabel(this.label, this.count);
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Flexible(
        child: Text(label,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11)),
      ),
      if (count > 0) ...[
        const SizedBox(width: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          decoration: BoxDecoration(
            color: AppTheme.accent,
            borderRadius: BorderRadius.circular(8)),
          child: Text('$count',
            style: const TextStyle(
              color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
        ),
      ],
    ],
  );
}

// ── Empty state ──────────────────────────────────────────────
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

// ── Place tile ───────────────────────────────────────────────
class _PlaceTile extends ConsumerWidget {
  final Map<String, dynamic> place;
  final VoidCallback onAction;
  const _PlaceTile({required this.place, required this.onAction});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owner = place['profiles'];
    final name  = owner?['display_name'] ?? 'Unknown';
    final phone = owner?['phone'] ?? 'No phone';
    final avatar = owner?['avatar_url'];

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Cover image if available
          if (place['cover_image_url'] != null) ...[
  ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: SizedBox(
      height: 140,
      width: double.infinity,
      child: Image.network(
        place['cover_image_url'],
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      ),
    ),
  ),
  const SizedBox(height: 12),
],

          Row(children: [
            Expanded(child: Text(place['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
            Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)),
              child: Text((place['category'] ?? '').toUpperCase(),
                style: const TextStyle(color: AppTheme.primary, fontSize: 11, fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 4),
          if (place['address'] != null)
            Text(place['address'], style: const TextStyle(color: Colors.grey, fontSize: 13)),
          if (place['description'] != null) ...[
            const SizedBox(height: 8),
            Text(place['description'], maxLines: 2, overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
          ],
          const Divider(height: 20),
          Row(children: [
            CircleAvatar(radius: 16,
              backgroundImage: avatar != null ? NetworkImage(avatar) : null,
              child: avatar == null ? Text(name[0].toUpperCase(), style: const TextStyle(fontSize: 12)) : null),
            const SizedBox(width: 8),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Submitted by $name', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              Text(phone, style: const TextStyle(color: Colors.grey, fontSize: 12)),
            ])),
          ]),
          const SizedBox(height: 16),
          SizedBox(width: double.infinity, child: OutlinedButton.icon(
            onPressed: () => context.push('/place/${place['id']}'),
            icon: const Icon(Icons.visibility_outlined, size: 16),
            label: const Text('Preview full listing'),
          )),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: OutlinedButton.icon(
              onPressed: () => _action(context, ref, 'rejected'),
              icon: const Icon(Icons.close, color: Colors.red, size: 16),
              label: const Text('Reject', style: TextStyle(color: Colors.red)),
              style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.red)),
            )),
            const SizedBox(width: 12),
            Expanded(child: ElevatedButton.icon(
              onPressed: () => _action(context, ref, 'approved'),
              icon: const Icon(Icons.check, color: Colors.white, size: 16),
              label: const Text('Approve'),
            )),
          ]),
        ]),
      ),
    );
  }

  Future<void> _action(BuildContext context, WidgetRef ref, String status) async {
    await ref.read(claimRepoProvider).updatePlaceStatus(place['id'], status);
    onAction();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(status == 'approved' ? '✅ Place approved!' : 'Place rejected.'),
      backgroundColor: status == 'approved' ? AppTheme.primary : Colors.red));
    }
  }
}

// ── Event tile ───────────────────────────────────────────────
class _EventTile extends ConsumerWidget {
  final Map<String, dynamic> event;
  final VoidCallback onAction;
  const _EventTile({required this.event, required this.onAction});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final organizer = event['profiles'];
    final name   = organizer?['display_name'] ?? 'Unknown';
    final phone  = organizer?['phone'] ?? 'No phone';
    final avatar = organizer?['avatar_url'];
    final startsAt = DateTime.tryParse(event['starts_at'] ?? '');

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (event['cover_image_url'] != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(event['cover_image_url'], height: 140, width: double.infinity, fit: BoxFit.cover)),
          if (event['cover_image_url'] != null) const SizedBox(height: 12),

          Row(children: [
            Expanded(child: Text(event['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
            Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: AppTheme.accent.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)),
              child: Text((event['category'] ?? '').toUpperCase(),
                style: const TextStyle(color: AppTheme.accent, fontSize: 11, fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 4),
          if (startsAt != null)
            Text('📅 ${startsAt.day}/${startsAt.month}/${startsAt.year}  ${startsAt.hour}:${startsAt.minute.toString().padLeft(2,'0')}',
              style: const TextStyle(color: Colors.grey, fontSize: 13)),
          if (event['venue_name'] != null)
            Text('📍 ${event['venue_name']}', style: const TextStyle(color: Colors.grey, fontSize: 13)),
          if (event['description'] != null) ...[
            const SizedBox(height: 8),
            Text(event['description'], maxLines: 2, overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
          ],
          const Divider(height: 20),
          Row(children: [
            CircleAvatar(radius: 16,
              backgroundImage: avatar != null ? NetworkImage(avatar) : null,
              child: avatar == null ? Text(name[0].toUpperCase(), style: const TextStyle(fontSize: 12)) : null),
            const SizedBox(width: 8),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Submitted by $name', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              Text(phone, style: const TextStyle(color: Colors.grey, fontSize: 12)),
            ])),
          ]),
          const SizedBox(height: 16),
          SizedBox(width: double.infinity, child: OutlinedButton.icon(
            onPressed: () => context.push('/event/${event['id']}'),
            icon: const Icon(Icons.visibility_outlined, size: 16),
            label: const Text('Preview full listing'),
          )),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: OutlinedButton.icon(
              onPressed: () => _action(context, ref, 'rejected'),
              icon: const Icon(Icons.close, color: Colors.red, size: 16),
              label: const Text('Reject', style: TextStyle(color: Colors.red)),
              style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.red)),
            )),
            const SizedBox(width: 12),
            Expanded(child: ElevatedButton.icon(
              onPressed: () => _action(context, ref, 'approved'),
              icon: const Icon(Icons.check, color: Colors.white, size: 16),
              label: const Text('Approve'),
            )),
          ]),
        ]),
      ),
    );
  }

  Future<void> _action(BuildContext context, WidgetRef ref, String status) async {
    await ref.read(claimRepoProvider).updateEventStatus(event['id'], status);
    onAction();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(status == 'approved' ? '✅ Event approved!' : 'Event rejected.'),
      backgroundColor: status == 'approved' ? AppTheme.primary : Colors.red));
    }
  }
}

// ── Claim tile ───────────────────────────────────────────────
class _ClaimTile extends ConsumerWidget {
  final Map<String, dynamic> claim;
  final VoidCallback onAction;
  const _ClaimTile({required this.claim, required this.onAction});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final claimant  = claim['claimant'];
    final name   = claimant?['display_name'] ?? 'Unknown';
    final phone  = claimant?['phone'] ?? 'No phone';
    final avatar = claimant?['avatar_url'];
    final placeName  = claim['places']?['name'];
    final eventTitle = claim['events']?['title'];
    final target  = placeName ?? eventTitle ?? 'Unknown';
    final isPlace = placeName != null;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(radius: 20,
              backgroundImage: avatar != null ? NetworkImage(avatar) : null,
              child: avatar == null ? Text(name[0].toUpperCase()) : null),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(phone, style: const TextStyle(color: Colors.grey, fontSize: 12)),
            ])),
            Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: isPlace ? AppTheme.primary.withValues(alpha: 0.1) : AppTheme.accent.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6)),
              child: Text(isPlace ? 'PLACE' : 'EVENT',
                style: TextStyle(color: isPlace ? AppTheme.primary : AppTheme.accent, fontSize: 11, fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 12),
          Text('Claiming: $target', style: const TextStyle(fontWeight: FontWeight.w600)),
          if (claim['message'] != null) ...[
            const SizedBox(height: 6),
            Text(claim['message'], style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
          ],
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: OutlinedButton.icon(
              onPressed: () => _reject(context, ref),
              icon: const Icon(Icons.close, color: Colors.red, size: 16),
              label: const Text('Reject', style: TextStyle(color: Colors.red)),
              style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.red)),
            )),
            const SizedBox(width: 12),
            Expanded(child: ElevatedButton.icon(
              onPressed: () => _approve(context, ref),
              icon: const Icon(Icons.check, color: Colors.white, size: 16),
              label: const Text('Approve'),
            )),
          ]),
        ]),
      ),
    );
  }

  Future<void> _approve(BuildContext context, WidgetRef ref) async {
    await ref.read(claimRepoProvider).approveClaim(
      claim['id'],
      placeId: claim['place_id'],
      eventId: claim['event_id'],
      claimantId: claim['claimant_id'],
    );
    onAction();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('✅ Claim approved!'), backgroundColor: AppTheme.primary));
    }
  }

  Future<void> _reject(BuildContext context, WidgetRef ref) async {
    await ref.read(claimRepoProvider).rejectClaim(claim['id']);
    onAction();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Claim rejected.'), backgroundColor: Colors.red));
    }
  }
}


class _ReportTile extends ConsumerWidget {
  final Map<String, dynamic> report;
  final VoidCallback onAction;
  const _ReportTile({required this.report, required this.onAction});
  void _navigate(BuildContext context) {
  final placeId  = report['place_id'];
  final eventId  = report['event_id'];
  final reviewId = report['review_id'];

  if (placeId != null) {
    context.push('/place/$placeId');
  } else if (eventId != null) {
    context.push('/event/$eventId');
  } else if (reviewId != null) {
    // For reviews we navigate to the place it belongs to
    final place = report['reviews']?['place_id'];
    if (place != null) context.push('/place/$place');
  }
}
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reporter   = report['reporter'];
    final name       = reporter?['display_name'] ?? 'Unknown';
    final placeName  = report['places']?['name'];
    final eventTitle = report['events']?['title'];
    final reviewBody = report['reviews']?['body'];
    final reviewRating = report['reviews']?['rating'];
    final target  = placeName ?? eventTitle ?? (reviewBody != null ? '"$reviewBody"' : 'Unknown');
    final type    = (report['type'] as String).toUpperCase();
    final isPlace  = placeName != null;
    final isEvent  = eventTitle != null;
    final isReview = reviewBody != null;

    return GestureDetector(
      onTap: () => _navigate(context),
      child: Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Header
          Row(children: [
            const Icon(Icons.flag, color: Colors.red, size: 16),
            const SizedBox(width: 8),
            Expanded(child: Text('Reported by $name',
              style: const TextStyle(fontWeight: FontWeight.w600))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(6)),
              child: Text(type,
                style: TextStyle(color: Colors.red.shade700, fontSize: 11, fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 12),

          // What was reported
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(10)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(isReview ? 'Review content:' : isPlace ? 'Place:' : 'Event:',
                style: const TextStyle(fontSize: 12, color: Colors.grey)),
              const SizedBox(height: 4),
              Text(target, style: const TextStyle(fontWeight: FontWeight.w600)),
              if (isReview && reviewRating != null) ...[
                const SizedBox(height: 4),
                Row(children: List.generate(5, (i) => Icon(
                  Icons.star, size: 14,
                  color: i < (reviewRating as int) ? Colors.amber : Colors.grey.shade300))),
              ],
            ]),
          ),
          const SizedBox(height: 10),

          // Reason
          Row(children: [
            const Icon(Icons.info_outline, size: 14, color: Colors.grey),
            const SizedBox(width: 6),
            Expanded(child: Text('Reason: ${report['reason']}',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 13))),
          ]),
          const SizedBox(height: 16),

          // Action buttons
          // Row 1: Dismiss + Mark Reviewed
          Row(children: [
            Expanded(child: OutlinedButton.icon(
              onPressed: () => _dismiss(context, ref),
              icon: const Icon(Icons.check_circle_outline, size: 16),
              label: const Text('Dismiss'),
            )),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton.icon(
              onPressed: () => _markReviewed(context, ref),
              icon: const Icon(Icons.visibility_outlined, size: 16),
              label: const Text('Reviewed'),
            )),
          ]),
          const SizedBox(height: 8),

          // Row 2: Delete action (red, only if content still exists)
          if (isPlace || isEvent || isReview)
            SizedBox(width: double.infinity, child: ElevatedButton.icon(
              onPressed: () => _confirmDelete(context, ref),
              icon: const Icon(Icons.delete_outline, color: Colors.white, size: 16),
              label: Text('Delete ${isReview ? 'Review' : isPlace ? 'Place' : 'Event'}'),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            )),
        ]),
      ),),
    );
  }

  
  Future<void> _dismiss(BuildContext context, WidgetRef ref) async {
    await ref.read(reportRepoProvider).dismissReport(report['id']);
    onAction();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Report dismissed.')));
    }
  }

  Future<void> _markReviewed(BuildContext context, WidgetRef ref) async {
    await ref.read(reportRepoProvider).markReviewed(report['id']);
    onAction();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Marked as reviewed.')));
    }
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final isPlace  = report['places'] != null;
    final isEvent  = report['events'] != null;
    final isReview = report['reviews'] != null;
    final label    = isReview ? 'review' : isPlace ? 'place' : 'event';

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete this $label?'),
        content: Text('This will permanently delete the $label. This cannot be undone.'),
        actionsAlignment: MainAxisAlignment.spaceBetween,
      actions: [
        Row(children: [
          Expanded(child: OutlinedButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          )),
          const SizedBox(width: 12),
          Expanded(child: ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          )),
        ]),
      ],
      ),
    );

    if (confirm != true) return;

    try {
      final repo = ref.read(reportRepoProvider);
      if (isPlace) {
        await repo.deleteReportedPlace(report['id'], report['place_id']);
      } else if (isEvent) {
        await repo.deleteReportedEvent(report['id'], report['event_id']);
      } else if (isReview) {
        await repo.deleteReportedReview(report['id'], report['review_id']);
      }
      onAction();
      onAction();
await Future.delayed(const Duration(milliseconds: 300));
if (context.mounted) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('✅ ${label[0].toUpperCase()}${label.substring(1)} deleted.'),
        backgroundColor: AppTheme.primary));
}
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyError(e, fallback: "Couldn't load this. Pull down to refresh.")), backgroundColor: Colors.red));
      }
    }
  }
}