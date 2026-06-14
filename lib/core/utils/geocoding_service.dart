import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// Lightweight forward-geocoding via OpenStreetMap's Nominatim service.
///
/// Matches the app's OSM tile stack (no API key). Nominatim's usage policy
/// requires a descriptive User-Agent and at most ~1 request/second, which is
/// fine for the one-off "locate from address" action on the create screens.
///
/// Ethiopian addresses are often unstructured, so results are a *best-effort
/// head start*: callers should always let the user confirm/adjust the pin on
/// the map rather than trust the coordinates blindly.
class GeocodingService {
  static const _base = 'https://nominatim.openstreetmap.org/search';
  static const _userAgent = 'DSpot/1.0 (https://dspot.app)';

  /// Returns the best-match coordinate for [address] + [city], or null if the
  /// query is empty, nothing was found, or the request failed.
  Future<LatLng?> geocode({String? address, required String city}) async {
    final parts = [
      if (address != null && address.trim().isNotEmpty) address.trim(),
      if (city.trim().isNotEmpty) city.trim(),
    ];
    if (parts.isEmpty) return null;
    final query = parts.join(', ');

    final uri = Uri.parse(_base).replace(queryParameters: {
      'q': query,
      'format': 'json',
      'limit': '1',
    });

    try {
      final res = await http
          .get(uri, headers: {'User-Agent': _userAgent})
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      final data = jsonDecode(res.body);
      if (data is! List || data.isEmpty) return null;
      final first = data.first as Map<String, dynamic>;
      final lat = double.tryParse(first['lat']?.toString() ?? '');
      final lon = double.tryParse(first['lon']?.toString() ?? '');
      if (lat == null || lon == null) return null;
      return LatLng(lat, lon);
    } catch (_) {
      return null;
    }
  }
}
