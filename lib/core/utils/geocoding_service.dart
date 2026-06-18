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
/// Result of a reverse-geocode lookup. Either field may be empty if Nominatim
/// couldn't resolve it.
class ReverseGeocodeResult {
  final String city;
  final String address;
  const ReverseGeocodeResult({required this.city, required this.address});
}

class GeocodingService {
  static const _base = 'https://nominatim.openstreetmap.org/search';
  static const _reverseBase = 'https://nominatim.openstreetmap.org/reverse';
  static const _userAgent = 'DSpot/1.0 (https://dspot.app)';

  /// Reverse-geocodes [lat]/[lng] into a best-effort city + street address.
  /// Returns null if nothing was found or the request failed. Like forward
  /// geocoding, treat this as a head start the user can edit — Ethiopian
  /// coverage is patchy.
  Future<ReverseGeocodeResult?> reverseGeocode(double lat, double lng) async {
    final uri = Uri.parse(_reverseBase).replace(queryParameters: {
      'lat': lat.toString(),
      'lon': lng.toString(),
      'format': 'json',
      'zoom': '18',
      'addressdetails': '1',
    });
    try {
      final res = await http
          .get(uri, headers: {'User-Agent': _userAgent})
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      final data = jsonDecode(res.body);
      if (data is! Map<String, dynamic>) return null;
      final addr = data['address'];
      if (addr is! Map<String, dynamic>) return null;

      // City can come back under several keys depending on the place.
      final city = (addr['city'] ?? addr['town'] ?? addr['village'] ??
          addr['municipality'] ?? addr['county'] ?? '').toString().trim();
      // Build a short street address from the most specific parts available.
      final road = (addr['road'] ?? addr['pedestrian'] ?? addr['neighbourhood'] ??
          addr['suburb'] ?? '').toString().trim();
      final houseNumber = (addr['house_number'] ?? '').toString().trim();
      final street = [houseNumber, road].where((s) => s.isNotEmpty).join(' ').trim();

      return ReverseGeocodeResult(city: city, address: street);
    } catch (_) {
      return null;
    }
  }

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
