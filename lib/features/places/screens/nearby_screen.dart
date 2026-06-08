import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import '../../../app/theme.dart';
import '../../../core/models/place.dart';
import '../../../core/repositories/place_repository.dart';

final _nearbyDataProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  LocationPermission permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied) throw 'Location permission denied';
  }
  final position = await Geolocator.getCurrentPosition();
  final places = await ref.read(placeRepoProvider).getNearbyPlaces(
    lat: position.latitude, lng: position.longitude);
  return {'position': position, 'places': places};
});

class NearbyScreen extends ConsumerWidget {
  const NearbyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dataAsync = ref.watch(_nearbyDataProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Near Me')),
      body: dataAsync.when(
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
          ElevatedButton(onPressed: () => ref.refresh(_nearbyDataProvider), child: const Text('Try Again')),
        ])),
        data: (data) {
          final position = data['position'] as Position;
          final places = data['places'] as List<Place>;
          final userLatLng = LatLng(position.latitude, position.longitude);

          return places.isEmpty
            ? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.location_searching, size: 64, color: Colors.grey),
                SizedBox(height: 16),
                Text('No places found within 10km', style: TextStyle(color: Colors.grey)),
              ]))
            : Column(children: [
                SizedBox(
                  height: 300,
                  child: FlutterMap(
                    options: MapOptions(
                      initialCenter: userLatLng,
                      initialZoom: 13,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: 'https://cartodb-basemaps-{s}.global.ssl.fastly.net/dark_all/{z}/{x}/{y}.png',
                        subdomains: const ['a', 'b', 'c', 'd'],
                        userAgentPackageName: 'com.example.habesha_spots',
                      ),
                      MarkerLayer(markers: [
                        // User location — red
                        Marker(
                          point: userLatLng,
                          width: 48, height: 48,
                          child: const Icon(Icons.my_location, color: Colors.red, size: 36),
                        ),
                        // Nearby places — green
                        ...places.where((p) => p.lat != null && p.lng != null).map((p) =>
                          Marker(
                            point: LatLng(p.lat!, p.lng!),
                            width: 40, height: 40,
                            child: GestureDetector(
                              onTap: () => context.push('/place/${p.id}'),
                              child: const Icon(Icons.location_pin, color: AppTheme.primary, size: 40)),
                          )),
                      ]),
                    ],
                  ),
                ),
                Expanded(child: RefreshIndicator(
                  onRefresh: () async => ref.refresh(_nearbyDataProvider),
                  child: ListView.builder(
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
                              ? Image.network(place.coverImageUrl!, width: 56, height: 56, fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(width: 56, height: 56,
                                    color: Colors.grey.shade200, child: const Icon(Icons.storefront, color: Colors.grey)))
                              : Container(width: 56, height: 56, color: Colors.grey.shade200,
                                  child: const Icon(Icons.storefront, color: Colors.grey))),
                          title: Text(place.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                            [if (place.address != null) place.address!, if (place.city.isNotEmpty) place.city].join(', '),
                            style: const TextStyle(color: Colors.grey, fontSize: 12)),
                          trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                          onTap: () => context.push('/place/${place.id}'),
                        ),
                      );
                    },
                  ),
                )),
              ]);
        },
      ),
    );
  }
}