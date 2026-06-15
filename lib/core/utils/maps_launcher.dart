import 'package:url_launcher/url_launcher.dart';

/// Opens turn-by-turn directions to [lat], [lng] in the device's maps app
/// (Google Maps on Android, falls back to the browser). The universal
/// `?api=1&destination=` URL works across Android, iOS and web.
Future<void> openDirections(double lat, double lng) async {
  final uri = Uri.parse(
    'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng',
  );
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}
