import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import '../../../app/theme.dart';
import '../../../core/models/place.dart';
import '../../../core/repositories/place_repository.dart';

final nearbyPlacesProvider = FutureProvider<List<Place>>((ref) async {
  LocationPermission permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied) throw 'Location permission denied';
  }
  final position = await Geolocator.getCurrentPosition();
  return ref.read(placeRepoProvider).getNearbyPlaces(
    lat: position.latitude, lng: position.longitude);
});

class NearbyScreen extends ConsumerWidget {
  const NearbyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nearbyAsync = ref.watch(nearbyPlacesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Near Me')),
      body: nearbyAsync.when(
        loading: () => const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('Finding places near you...', style: TextStyle(color: Colors.grey)),
        ])),
        error: (e, _) => Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.location_off, size: 64, color: Colors.grey),
          const SizedBox(height: 16),
          Text('$e', style: const TextStyle(color: Colors.grey), textAlign: TextAlign.center),
          const SizedBox(height: 16),
          ElevatedButton(onPressed: () => ref.refresh(nearbyPlacesProvider), child: const Text('Try Again')),
        ])),
        data: (places) => places.isEmpty
          ? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.location_searching, size: 64, color: Colors.grey),
              SizedBox(height: 16),
              Text('No places found within 10km', style: TextStyle(color: Colors.grey)),
            ]))
          : Column(children: [
              // Map view
              SizedBox(
                height: 300,
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: LatLng(places.first.lat!, places.first.lng!),
                    initialZoom: 13,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.habesha_spots',
                    ),
                    MarkerLayer(
                      markers: places.where((p) => p.lat != null && p.lng != null).map((p) =>
                        Marker(
                          point: LatLng(p.lat!, p.lng!),
                          width: 40, height: 40,
                          child: GestureDetector(
                            onTap: () => context.push('/place/${p.id}'),
                            child: const Icon(Icons.location_pin, color: AppTheme.primary, size: 40)),
                        )).toList(),
                    ),
                  ],
                ),
              ),

              // Places list below map
              Expanded(child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: places.length,
                itemBuilder: (_, i) {
                  final place = places[i];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(12),
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: place.coverImageUrl != null
                          ? Image.network(place.coverImageUrl!, width: 56, height: 56, fit: BoxFit.cover)
                          : Container(width: 56, height: 56, color: Colors.grey.shade200,
                              child: const Icon(Icons.storefront, color: Colors.grey))),
                      title: Text(place.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(place.address ?? place.city, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                      trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                      onTap: () => context.push('/place/${place.id}'),
                    ),
                  );
                },
              )),
            ]),
      ),
    );
  }
}