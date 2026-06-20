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
import '../features/admin/announcement_screen.dart';
import '../features/places/screens/my_listings_screen.dart';
import '../features/events/screens/my_events_screen.dart';
import '../features/places/screens/edit_place_screen.dart';
import '../features/profile/screens/my_reviews_screen.dart';
import '../features/profile/screens/saved_screen.dart';
import '../features/auth/screens/phone_auth_screen.dart';
import '../features/auth/screens/verify_email_screen.dart';
import '../features/auth/screens/forgot_password_screen.dart';
import '../features/auth/screens/onboarding_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/utils/notification_service.dart';
import '../features/places/screens/nearby_screen.dart';
import '../features/notifications/notifications_screen.dart';

// in routes:


final routerProvider = Provider<GoRouter>((ref) => GoRouter(
  initialLocation: '/',
 redirect: (context, state) async {
  final session = Supabase.instance.client.auth.currentSession;
  final isAuth = session != null;
  final isAuthRoute = state.matchedLocation.startsWith('/auth');
  final isOnboarding = state.matchedLocation == '/onboarding';

  final prefs = await SharedPreferences.getInstance();
  final onboardingDone = prefs.getBool('onboarding_done') ?? false;

  if (!onboardingDone && !isOnboarding) return '/onboarding';

  // Browse-first: guests can explore everything; only PERSONAL routes require
  // auth. Personal actions inside browse screens (save, RSVP, review, etc.) are
  // gated separately via ensureSignedIn().
  final loc = state.matchedLocation;
  const authRequiredExact = {
    '/profile', '/profile/edit', '/saved', '/notifications',
    '/my-listings', '/my-events', '/my-reviews',
    '/place/create', '/event/create',
  };
  final authRequired = authRequiredExact.contains(loc) ||
      loc.startsWith('/admin') || loc.endsWith('/edit');
  if (!isAuth && authRequired) return '/auth/login';

  if (isAuth && isAuthRoute && state.matchedLocation != '/auth/role') return '/';

  // Admin routes require the admin role. Data is already RLS-protected server-side;
  // this stops non-admins from even opening the admin screens (defense-in-depth).
  if (isAuth && state.matchedLocation.startsWith('/admin')) {
    try {
      final me = await Supabase.instance.client
          .from('profiles').select('role').eq('id', session.user.id).single();
      if (me['role'] != 'admin') return '/';
    } catch (_) {
      return '/';
    }
  }

  // Initialize notifications when user is authenticated
  if (isAuth) {
    NotificationService().initialize();
  }

  return null;
},
  routes: [
    GoRoute(path: '/auth/login',    builder: (_, __) => const LoginScreen()),
    GoRoute(path: '/auth/register', builder: (_, __) => const RegisterScreen()),
    GoRoute(path: '/auth/role',     builder: (_, __) => const RoleSelectScreen()),
    GoRoute(path: '/auth/phone', builder: (_, __) => const PhoneAuthScreen()),
    GoRoute(path: '/auth/verify', builder: (_, s) => VerifyEmailScreen(email: s.uri.queryParameters['email'] ?? '')),
    GoRoute(path: '/auth/forgot', builder: (_, __) => const ForgotPasswordScreen()),
    GoRoute(path: '/admin/claims', builder: (_, __) => const ClaimsScreen()),
    GoRoute(path: '/admin/announcement', builder: (_, __) => const AnnouncementScreen()),
    GoRoute(path: '/my-listings', builder: (_, __) => const MyListingsScreen()),
    GoRoute(path: '/my-events',   builder: (_, __) => const MyEventsScreen()),
    GoRoute(path: '/my-reviews', builder: (_, __) => const MyReviewsScreen()),
    GoRoute(path: '/place/:id/edit', builder: (_, s) => EditPlaceScreen(placeId: s.pathParameters['id']!)),
    GoRoute(path: '/saved', builder: (_, __) => const SavedScreen()),
    GoRoute(path: '/onboarding', builder: (_, __) => const OnboardingScreen()),
    GoRoute(path: '/nearby', builder: (_, __) => const NearbyScreen()),
    GoRoute(path: '/notifications', builder: (_, __) => const NotificationsScreen()),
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
