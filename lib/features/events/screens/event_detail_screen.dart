import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../app/theme.dart';
import '../../../core/models/event.dart';
import '../../../core/repositories/event_repository.dart';
import '../../../core/repositories/claim_repository.dart';
import '../../../core/supabase_client.dart';
import '../../../core/utils/maps_launcher.dart';
import '../../../core/utils/error_messages.dart';
import '../../../core/utils/auth_guard.dart';
import '../../../core/widgets/bookmark_button.dart';
import '../../../core/widgets/category_marker.dart';
import '../../../core/widgets/going_button.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/widgets/report_button.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

final eventDetailProvider = FutureProvider.autoDispose.family<Event, String>((ref, id) async {
  return ref.read(eventRepoProvider).getById(id);
});

class EventDetailScreen extends ConsumerWidget {
  final String eventId;
  const EventDetailScreen({super.key, required this.eventId});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eventAsync = ref.watch(eventDetailProvider(eventId));
    return eventAsync.when(
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(body: Center(child: Text(friendlyError(e, fallback: "Couldn't load this event. Please try again.")))),
      data: (event) => _EventDetailView(event: event),
    );
  }
}

class _EventDetailView extends StatelessWidget {
  final Event event;
  const _EventDetailView({required this.event});
  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('EEEE, MMMM d, yyyy');
    final timeFmt = DateFormat('h:mm a');
    return Scaffold(
      body: CustomScrollView(slivers: [
        SliverAppBar(
          expandedHeight: 240, pinned: true,
          actions: [
            IconButton(
              icon: const Icon(Icons.share_outlined, color: Colors.white),
              onPressed: () {
                final fmt = DateFormat('EEE, MMM d • h:mm a');
                final venueLine = event.venueName != null
                  ? '📍 ${event.venueName}${event.address != null ? ', ${event.address}' : ''}\n'
                  : (event.address != null ? '📍 ${event.address}\n' : '');
                Share.share(
                  '🎉 ${event.title}\n\n'
                  '📅 ${fmt.format(event.startsAt)}\n'
                  '$venueLine'
                  '${event.isFree ? '✅ Free Entry' : '💰 ${event.priceLabel ?? 'Paid'}'}\n'
                  '${event.registrationUrl != null ? '\n🎟️ ${event.registrationUrl}\n' : ''}'
                  '\nFound on DSpot — discover where you at.',
                );
              },
            ),
            ReportButton(eventId: event.id, color: Colors.white),
            BookmarkButton(eventId: event.id, color: Colors.white),
          ],
          flexibleSpace: FlexibleSpaceBar(
            background: event.coverImageUrl != null
              ? CachedNetworkImage(imageUrl: event.coverImageUrl!, fit: BoxFit.cover)
              : Container(color: AppTheme.primary.withValues(alpha: 0.3), child: const Icon(Icons.event, size: 80, color: AppTheme.primary)),
          ),
        ),
        SliverToBoxAdapter(child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                child: Text(event.category.toUpperCase(), style: const TextStyle(color: AppTheme.primary, fontSize: 11, fontWeight: FontWeight.w700))),
              const SizedBox(width: 8),
              Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: event.isFree ? Colors.green.shade50 : Colors.orange.shade50, borderRadius: BorderRadius.circular(8)),
                child: Text(event.isFree ? 'FREE' : (event.priceLabel ?? 'Paid'),
                  style: TextStyle(color: event.isFree ? Colors.green : Colors.orange, fontSize: 11, fontWeight: FontWeight.w700))),
            ]),
            const SizedBox(height: 12),
              if (event.claimedBy != null && event.claimedByProfile != null)
                _ClaimedBadge(profile: event.claimedByProfile!)
              else
                _ClaimButton(eventId: event.id),
            const SizedBox(height: 12),
            Text(event.title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),

            GoingButton(eventId: event.id, eventTitle: event.title, startsAt: event.startsAt),
            const SizedBox(height: 20),

            _DetailRow(Icons.calendar_today_outlined, dateFmt.format(event.startsAt)),
            const SizedBox(height: 10),
            _DetailRow(Icons.access_time_outlined,
              event.endsAt != null
                ? '${timeFmt.format(event.startsAt)} – ${timeFmt.format(event.endsAt!)}'
                : timeFmt.format(event.startsAt)),
            if (event.venueName != null) ...[
              const SizedBox(height: 10),
              _DetailRow(Icons.location_on_outlined, '${event.venueName}${event.address != null ? '\n${event.address}' : ''}'),
            ],
            if (event.description != null) ...[
              const SizedBox(height: 24),
              Text('About This Event', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(event.description!, style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.7, color: Colors.grey.shade700)),
            ],
            if (event.lat != null && event.lng != null) ...[
  const SizedBox(height: 20),
  Text('Location', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
  const SizedBox(height: 8),
  ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: SizedBox(
      height: 180,
      child: FlutterMap(
        options: MapOptions(
          initialCenter: LatLng(event.lat!, event.lng!),
          initialZoom: 15,
          interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.habesha_spots',
          ),
          MarkerLayer(markers: [
            Marker(
              point: LatLng(event.lat!, event.lng!),
              width: 48, height: 48,
              child: CategoryMarker(category: event.category, isEvent: true, size: 48),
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
      onPressed: () => openDirections(event.lat!, event.lng!),
      icon: const Icon(Icons.directions_outlined, color: Colors.white),
      label: const Text('Get directions'),
    ),
  ),
  const SizedBox(height: 8),
  // Coordinates row — tap to copy
  GestureDetector(
    onTap: () {
      final coords = '${event.lat!.toStringAsFixed(6)}, ${event.lng!.toStringAsFixed(6)}';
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
          '${event.lat!.toStringAsFixed(6)}, ${event.lng!.toStringAsFixed(6)}',
          style: const TextStyle(color: Colors.grey, fontSize: 13))),
        const Icon(Icons.copy_outlined, size: 16, color: Colors.grey),
      ]),
    ),
  ),
],
            const SizedBox(height: 32),
            if (event.registrationUrl != null)
              ElevatedButton.icon(
                onPressed: () => launchUrl(Uri.parse(event.registrationUrl!), mode: LaunchMode.externalApplication),
                icon: const Icon(Icons.open_in_new, color: Colors.white),
                label: const Text('Register / Get Tickets'),
              ),
          ]),
        )),
      ]),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _DetailRow(this.icon, this.text);
  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Icon(icon, size: 18, color: Colors.grey),
    const SizedBox(width: 10),
    Expanded(child: Text(text, style: TextStyle(color: Colors.grey.shade700, height: 1.4))),
  ]);
}
class _ClaimedBadge extends StatelessWidget {
  final Map<String, dynamic> profile;
  const _ClaimedBadge({required this.profile});

  @override
  Widget build(BuildContext context) {
    final name = profile['display_name'] ?? 'Organizer';
    final avatar = profile['avatar_url'];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.primary.withValues(alpha: 0.3)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.verified, color: AppTheme.primary, size: 18),
        const SizedBox(width: 8),
        CircleAvatar(radius: 14,
          backgroundImage: avatar != null ? NetworkImage(avatar) : null,
          child: avatar == null ? Text(name[0].toUpperCase(), style: const TextStyle(fontSize: 12)) : null),
        const SizedBox(width: 8),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Official Organizer', style: TextStyle(color: AppTheme.primary, fontSize: 11, fontWeight: FontWeight.w600)),
          Text(name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
        ])),
      ]),
    );
  }
}

class _ClaimButton extends ConsumerStatefulWidget {
  final String eventId;
  const _ClaimButton({required this.eventId});
  @override
  ConsumerState<_ClaimButton> createState() => _ClaimButtonState();
}

class _ClaimButtonState extends ConsumerState<_ClaimButton> {
  bool _loading = false;

  Future<void> _submit() async {
    if (!ensureSignedIn(context, action: 'claim this event')) return;
    final uid = supabase.auth.currentUser!.id;

    final profileData = await supabase.from('profiles').select('role').eq('id', uid).single();
    final role = profileData['role'];
    if (!mounted) return;
    if (role != 'organizer' && role != 'admin') {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Only event organizers can claim an event. Change your role in Profile.'),
        backgroundColor: Colors.orange));
      return;
    }

    final already = await ref.read(claimRepoProvider).hasExistingClaim(eventId: widget.eventId);
    if (already && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('You already have a pending claim for this event.'),
        backgroundColor: Colors.orange));
      return;
    }

    final message = await _showDialog();
    if (message == null || message.isEmpty) return;

    setState(() => _loading = true);
    try {
      await ref.read(claimRepoProvider).submitClaim(eventId: widget.eventId, message: message);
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
        title: const Text('Claim this event'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Describe your ownership — we will verify before approving.',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
          const SizedBox(height: 16),
          TextField(controller: ctrl, maxLines: 3,
            decoration: const InputDecoration(hintText: 'e.g. I am the organizer, phone: 09...')),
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
    label: const Text('Claim this event', style: TextStyle(color: AppTheme.primary)),
    style: OutlinedButton.styleFrom(side: const BorderSide(color: AppTheme.primary)),
  );
}