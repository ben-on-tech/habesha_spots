import 'package:supabase_flutter/supabase_flutter.dart';

/// Converts any thrown error into a short, user-friendly message — so the UI
/// never shows raw exceptions / stack traces to people.
///
/// Supabase [AuthException] messages are already human-readable (e.g.
/// "Invalid login credentials", "Email not confirmed"), so those are passed
/// through. Network/timeout errors get a clear hint. Everything else falls back
/// to [fallback].
String friendlyError(Object error, {String fallback = 'Something went wrong. Please try again.'}) {
  if (error is AuthException) return error.message;

  final s = error.toString().toLowerCase();
  if (s.contains('socketexception') ||
      s.contains('failed host lookup') ||
      s.contains('network is unreachable') ||
      s.contains('connection closed') ||
      s.contains('connection refused') ||
      s.contains('clientexception')) {
    return 'No internet connection. Please check your network and try again.';
  }
  if (s.contains('timeout') || s.contains('timed out') || s.contains('deadline')) {
    return 'This is taking too long. Please check your connection and try again.';
  }
  return fallback;
}
