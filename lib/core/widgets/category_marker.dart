import 'package:flutter/material.dart';
import '../../app/theme.dart';

/// A map pin whose glyph reflects the place/event **category**, while the pin
/// colour stays on-brand: green for places, orange for events.
///
/// Used wherever places/events are plotted (Nearby + the detail screens). One
/// shared widget keeps the category→icon mapping in a single source of truth.
class CategoryMarker extends StatelessWidget {
  final String category;
  final bool isEvent;
  final double size;

  const CategoryMarker({
    super.key,
    required this.category,
    this.isEvent = false,
    this.size = 40,
  });

  static const _placeIcons = <String, IconData>{
    'food': Icons.restaurant,
    'cafe': Icons.local_cafe,
    'lounge': Icons.weekend,
    'club': Icons.nightlife,
    'bar': Icons.local_bar,
    'apparel': Icons.checkroom,
    'salon': Icons.content_cut,
    'spa': Icons.spa,
    'gym': Icons.fitness_center,
    'hotel': Icons.hotel,
    'supermarket': Icons.shopping_cart,
    'pharmacy': Icons.local_pharmacy,
    'hospital': Icons.local_hospital,
    'bank': Icons.account_balance,
    'services': Icons.build,
    'other': Icons.place,
  };

  static const _eventIcons = <String, IconData>{
    'music': Icons.music_note,
    'art': Icons.palette,
    'food': Icons.restaurant,
    'sports': Icons.sports_soccer,
    'business': Icons.business_center,
    'education': Icons.school,
    'community': Icons.groups,
    'nightlife': Icons.nightlife,
    'other': Icons.event,
  };

  /// Resolves the glyph for a [category], falling back to a sensible default.
  static IconData iconFor(String category, {bool isEvent = false}) {
    final map = isEvent ? _eventIcons : _placeIcons;
    return map[category] ?? (isEvent ? Icons.event : Icons.place);
  }

  @override
  Widget build(BuildContext context) {
    final color = isEvent ? AppTheme.accent : AppTheme.primary;
    return Stack(
      alignment: Alignment.center,
      children: [
        Icon(Icons.location_pin, color: color, size: size),
        // White badge sitting in the bulb of the teardrop, holding the glyph.
        Positioned(
          top: size * 0.13,
          child: Container(
            width: size * 0.5,
            height: size * 0.5,
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Icon(iconFor(category, isEvent: isEvent), color: color, size: size * 0.34),
          ),
        ),
      ],
    );
  }
}
