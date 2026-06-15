import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app/router.dart';
import 'app/theme.dart';
import 'core/utils/notification_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await NotificationService().showLocalNotification(message);
}

Future<void> main() async {
  final widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

  // Custom error handler
  ErrorWidget.builder = (FlutterErrorDetails details) {
    final error = details.exception.toString();
    if (error.contains('RenderFlex') ||
        error.contains('overflowed') ||
        error.contains('RenderBox') ||
        error.contains('pixels')) {
      return const SizedBox.shrink();
    }
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.error_outline, color: Color(0xFF1DB954), size: 64),
        const SizedBox(height: 16),
        const Text('Oops! Something went wrong',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        const Text("It's us, not you. Please restart the app.",
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey, fontSize: 15)),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: () {},
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF1DB954),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          child: const Text('OK', style: TextStyle(color: Colors.white)),
        ),
      ]),
    );
  };

  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  await Supabase.initialize(
    url: const String.fromEnvironment('SUPABASE_URL'),
    publishableKey: const String.fromEnvironment('SUPABASE_ANON_KEY'),
  );
// Add before runApp
FlutterError.onError = (details) {
  if (details.exception.toString().contains('404') ||
      details.exception.toString().contains('image') ||
      details.exception.toString().contains('cache')) {
    return;
  }
  FlutterError.presentError(details);
};
  FlutterNativeSplash.remove();
  runApp(const ProviderScope(child: HabeshaSpots()));
}

class HabeshaSpots extends ConsumerWidget {
  const HabeshaSpots({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'DSpot',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      routerConfig: router,
    );
  }
}