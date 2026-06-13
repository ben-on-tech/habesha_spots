import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme.dart';
import '../../../core/models/profile.dart';
import '../../../core/repositories/profile_repository.dart';
import '../../../core/supabase_client.dart';
import '../../../features/places/screens/home_screen.dart';
import '../../../features/events/screens/events_screen.dart';
import '../../../features/places/screens/my_listings_screen.dart';
import '../../../features/events/screens/my_events_screen.dart';
import '../../../features/profile/screens/my_reviews_screen.dart';
import '../../../features/profile/screens/saved_screen.dart';
import '../../../features/admin/claims_screen.dart';

final profileProvider = FutureProvider.autoDispose<UserProfile>((ref) async {
  // Small delay to ensure auth session is ready
  final uid = supabase.auth.currentUser?.id;
  if (uid == null) throw Exception('Not authenticated');
  return ref.read(profileRepoProvider).getMyProfile();
});
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(profileProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Profile'), actions: [
        IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => context.push('/profile/edit')),
      ]),
      body: profileAsync.when(
  loading: () => const Center(child: CircularProgressIndicator()),
  error: (e, _) {
    // If error is null value, try refreshing automatically
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.invalidate(profileProvider);
    });
    return const Center(child: CircularProgressIndicator());
  },
  data: (profile) => ListView(padding: const EdgeInsets.all(20), children: [
          Center(child: Column(children: [
            CircleAvatar(radius: 48,
              backgroundImage: profile.avatarUrl != null ? NetworkImage(profile.avatarUrl!) : null,
              backgroundColor: AppTheme.primary.withValues(alpha: 0.2),
              child: profile.avatarUrl == null ? Text(profile.displayName.isNotEmpty ? profile.displayName[0].toUpperCase() : '?',
                style: const TextStyle(fontSize: 36, color: AppTheme.primary, fontWeight: FontWeight.w700)) : null),
            const SizedBox(height: 12),
            Text(profile.displayName, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(color: AppTheme.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
              child: Text(_roleLabel(profile.role), style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w600, fontSize: 13))),
          ])),
          const SizedBox(height: 32),
          if (profile.bio != null) ...[
            Text(profile.bio!, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey.shade700, height: 1.5), textAlign: TextAlign.center),
            const SizedBox(height: 24),
          ],
          if (profile.phone != null) _InfoTile(Icons.phone_outlined, 'Phone', profile.phone!),
          if (profile.isAdmin) ...[
            const Divider(height: 32),
            _ActionTile(Icons.admin_panel_settings_outlined, 'Pending Claims',
              () => context.push('/admin/claims')),
            _ActionTile(Icons.campaign_outlined, 'New Announcement',
              () => context.push('/admin/announcement')),
          ],
          const Divider(height: 32),
          _ActionTile(Icons.bookmark_outline, 'Saved', () => context.push('/saved')),
          _ActionTile(Icons.storefront_outlined, 'My Listings', () => context.push('/my-listings')),
          _ActionTile(Icons.event_outlined, 'My Events', () => context.push('/my-events')),
          _ActionTile(Icons.rate_review_outlined, 'My Reviews', () => context.push('/my-reviews')),
          const Divider(height: 32),
          _ActionTile(Icons.logout, 'Sign Out', () async {
  await supabase.auth.signOut();
  ref.invalidate(profileProvider);
  ref.invalidate(placesProvider);
  ref.invalidate(featuredPlacesProvider);
  ref.invalidate(eventsProvider);
  ref.invalidate(myListingsProvider);
  ref.invalidate(myEventsProvider);
  ref.invalidate(myReviewsProvider);
  ref.invalidate(savedPlacesProvider);
  ref.invalidate(savedEventsProvider);
  ref.invalidate(pendingClaimsProvider);
  ref.invalidate(pendingPlacesProvider);
  ref.invalidate(pendingEventsProvider);
  if (context.mounted) context.go('/auth/login');
},color:Colors.red),
        ]),
      ),
    );
  }

  String _roleLabel(String role) {
    switch (role) {
      case 'business_owner': return '🏪 Business Owner';
      case 'organizer': return '🎪 Event Organizer';
      case 'admin': return '🛡️ Admin';
      default: return '🌍 Explorer';
    }
  }
}

class _InfoTile extends StatelessWidget {
  final IconData icon; final String label, value;
  const _InfoTile(this.icon, this.label, this.value);
  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon, color: Colors.grey),
    title: Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12)),
    subtitle: Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
  );
}

class _ActionTile extends StatelessWidget {
  final IconData icon; final String label; final VoidCallback onTap; final Color? color;
  const _ActionTile(this.icon, this.label, this.onTap, {this.color});
  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon, color: color ?? Colors.grey),
    title: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w500)),
    trailing: const Icon(Icons.chevron_right, color: Colors.grey),
    onTap: onTap,
  );
}
