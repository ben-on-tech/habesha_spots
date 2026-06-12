import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../../app/theme.dart';

class MapPickerScreen extends StatefulWidget {
  final double? initialLat;
  final double? initialLng;
  const MapPickerScreen({super.key, this.initialLat, this.initialLng});

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  late MapController _mapController;
  LatLng? _selectedLocation;
  bool _loadingLocation = false;

  // Default to Addis Ababa
  static const _defaultLocation = LatLng(9.0320, 38.7469);

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    if (widget.initialLat != null && widget.initialLng != null) {
      _selectedLocation = LatLng(widget.initialLat!, widget.initialLng!);
    }
  }

  Future<void> _goToMyLocation() async {
    setState(() => _loadingLocation = true);
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return;
      }
      final position = await Geolocator.getCurrentPosition();
      final location = LatLng(position.latitude, position.longitude);
      setState(() => _selectedLocation = location);
      _mapController.move(location, 15);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not get location: $e')));
      }
    } finally {
      if (mounted) setState(() => _loadingLocation = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Drop a Pin'),
        actions: [
          if (_selectedLocation != null)
            TextButton(
              onPressed: () => Navigator.pop(context, _selectedLocation),
              child: const Text('Confirm', style: TextStyle(
                color: AppTheme.primary, fontWeight: FontWeight.w700, fontSize: 16)),
            ),
        ],
      ),
      body: Stack(children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _selectedLocation ?? _defaultLocation,
            initialZoom: 13,
            onTap: (_, point) => setState(() => _selectedLocation = point),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.example.habesha_spots',
            ),
            if (_selectedLocation != null)
              MarkerLayer(markers: [
                Marker(
                  point: _selectedLocation!,
                  width: 48, height: 48,
                  child: const Icon(Icons.location_pin, color: AppTheme.primary, size: 48),
                ),
              ]),
          ],
        ),

        // Instructions
        Positioned(
          top: 16, left: 16, right: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 8)],
            ),
            child: Row(children: [
              const Icon(Icons.touch_app_outlined, color: Colors.grey, size: 18),
              const SizedBox(width: 8),
              Text(
                _selectedLocation == null
                  ? 'Tap on the map to drop a pin'
                  : 'Tap anywhere to move the pin',
                style: const TextStyle(color: Colors.grey, fontSize: 13)),
            ]),
          ),
        ),

        // My location button
        Positioned(
          bottom: 32, right: 16,
          child: FloatingActionButton(
            onPressed: _loadingLocation ? null : _goToMyLocation,
            backgroundColor: Colors.white,
            child: _loadingLocation
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.my_location, color: AppTheme.primary),
          ),
        ),

        // Selected coordinates display
        if (_selectedLocation != null)
          Positioned(
            bottom: 32, left: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 8)],
              ),
              child: Text(
                '${_selectedLocation!.latitude.toStringAsFixed(5)}, ${_selectedLocation!.longitude.toStringAsFixed(5)}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey)),
            ),
          ),
      ]),
    );
  }
}