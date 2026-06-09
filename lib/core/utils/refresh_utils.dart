import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../features/places/screens/home_screen.dart';
import '../../../features/events/screens/events_screen.dart';
import '../../../features/admin/claims_screen.dart';
import '../../../features/profile/screens/profile_screen.dart';
import '../../../features/profile/screens/saved_screen.dart';
import '../../../features/places/screens/my_listings_screen.dart';
import '../../../features/events/screens/my_events_screen.dart';

void invalidateAll(WidgetRef ref) {
  // Places
  ref.invalidate(placesProvider);
  ref.invalidate(featuredPlacesProvider);
  // Events
  ref.invalidate(eventsProvider);
  // Admin
  ref.invalidate(pendingPlacesProvider);
  ref.invalidate(pendingEventsProvider);
  ref.invalidate(pendingClaimsProvider);
  ref.invalidate(pendingReportsProvider);
  // Profile
  ref.invalidate(profileProvider);
  ref.invalidate(savedPlacesProvider);
  ref.invalidate(savedEventsProvider);
  ref.invalidate(myListingsProvider);
  ref.invalidate(myEventsProvider);
}