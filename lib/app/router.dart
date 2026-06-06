import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'shell_screen.dart';
import '../features/auth/screens/login_screen.dart';
import '../features/auth/screens/register_screen.dart';
import '../features/auth/screens/role_select_screen.dart';
import '../features/places/screens/home_screen.dart';
import '../features/places/screens/place_detail_screen.dart';
import '../features/places/screens/create_place_screen.dart';
import '../features/events/screens/events_screen.dart';
import '../features/events/screens/event_detail_screen.dart';
import '../features/events/screens/create_event_screen.dart';
import '../features/search/search_screen.dart';
import '../features/profile/screens/profile_screen.dart';
import '../features/profile/screens/edit_profile_screen.dart';
import '../features/admin/claims_screen.dart';
import '../features/places/screens/my_listings_screen.dart';
import '../features/events/screens/my_events_screen.dart';
import '../features/places/screens/edit_place_screen.dart';
import '../features/profile/screens/my_reviews_screen.dart';
import '../features/profile/screens/saved_screen.dart';
import '../features/auth/screens/phone_auth_screen.dart';

// in routes:


final routerProvider = Provider<GoRouter>((ref) => GoRouter(
  initialLocation: '/',
 redirect: (context, state) {
  final session = Supabase.instance.client.auth.currentSession;
  final isAuth = session != null;
  final isAuthRoute = state.matchedLocation.startsWith('/auth');
  if (!isAuth && !isAuthRoute) return '/auth/login';
  // Allow the role screen even when authenticated
  if (isAuth && isAuthRoute && state.matchedLocation != '/auth/role') return '/';
  return null;
},
  routes: [
    GoRoute(path: '/auth/login',    builder: (_, __) => const LoginScreen()),
    GoRoute(path: '/auth/register', builder: (_, __) => const RegisterScreen()),
    GoRoute(path: '/auth/role',     builder: (_, __) => const RoleSelectScreen()),
    GoRoute(path: '/auth/phone', builder: (_, __) => const PhoneAuthScreen()),
    GoRoute(path: '/admin/claims', builder: (_, __) => const ClaimsScreen()),
    GoRoute(path: '/my-listings', builder: (_, __) => const MyListingsScreen()),
    GoRoute(path: '/my-events',   builder: (_, __) => const MyEventsScreen()),
    GoRoute(path: '/my-reviews', builder: (_, __) => const MyReviewsScreen()),
    GoRoute(path: '/place/:id/edit', builder: (_, s) => EditPlaceScreen(placeId: s.pathParameters['id']!)),
    GoRoute(path: '/saved', builder: (_, __) => const SavedScreen()),
    ShellRoute(
      builder: (_, __, child) => ShellScreen(child: child),
      routes: [
        GoRoute(path: '/',        builder: (_, __) => const HomeScreen()),
        GoRoute(path: '/events',  builder: (_, __) => const EventsScreen()),
        GoRoute(path: '/search',  builder: (_, __) => const SearchScreen()),
        GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen()),
      ],
    ),
    GoRoute(path: '/place/create',  builder: (_, __) => const CreatePlaceScreen()),
    GoRoute(path: '/place/:id',     builder: (_, s) => PlaceDetailScreen(placeId: s.pathParameters['id']!)),
    GoRoute(path: '/event/create',  builder: (_, __) => const CreateEventScreen()),
    GoRoute(path: '/event/:id',     builder: (_, s) => EventDetailScreen(eventId: s.pathParameters['id']!)),
    GoRoute(path: '/profile/edit',  builder: (_, __) => const EditProfileScreen()),
  ],
));
