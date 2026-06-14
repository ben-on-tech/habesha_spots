import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import '../../../app/theme.dart';
import '../../../core/models/place.dart';
import '../../../core/models/event.dart';
import '../../../core/repositories/place_repository.dart';
import '../../../core/repositories/event_repository.dart';
import '../../../core/widgets/category_marker.dart';

final _nearbyDataProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  LocationPermission permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied) throw 'Location permission denied';
  }
  final position = await Geolocator.getCurrentPosition();
  final places = await ref.read(placeRepoProvider).getNearbyPlaces(
    lat: position.latitude, lng: position.longitude);
  final events = await ref.read(eventRepoProvider).getNearbyEvents(
    lat: position.latitude, lng: position.longitude);
  return {'position': position, 'places': places, 'events': events};
});

class NearbyScreen extends ConsumerStatefulWidget {
  const NearbyScreen({super.key});
  @override
  ConsumerState<NearbyScreen> createState() => _NearbyScreenState();
}

class _NearbyScreenState extends ConsumerState<NearbyScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dataAsync = ref.watch(_nearbyDataProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Near Me'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Places'),
            Tab(text: 'Events'),
          ],
        ),
      ),
      body: dataAsync.when(
        loading: () => const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('Finding nearby spots...', style: TextStyle(color: Colors.grey)),
        ])),
        error: (e, _) => Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.location_off, size: 64, color: Colors.grey),
          const SizedBox(height: 16),
          Text('$e', style: const TextStyle(color: Colors.grey), textAlign: TextAlign.center),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () => ref.invalidate(_nearbyDataProvider),
            child: const Text('Try Again')),
        ])),
        data: (data) {
          final position = data['position'] as Position;
          final places   = data['places'] as List<Place>;
          final events   = data['events'] as List<Event>;
          final userLatLng = LatLng(position.latitude, position.longitude);

          return TabBarView(
            controller: _tabs,
            children: [
              // ── Places tab ────────────────────────────
              _NearbyMapList(
                userLatLng: userLatLng,
                markers: [
                  Marker(
                    point: userLatLng,
                    width: 48, height: 48,
                    child: const Icon(Icons.my_location, color: Colors.red, size: 36),
                  ),
                  ...places.where((p) => p.lat != null && p.lng != null).map((p) =>
                    Marker(
                      point: LatLng(p.lat!, p.lng!),
                      width: 40, height: 40,
                      child: GestureDetector(
                        onTap: () => context.push('/place/${p.id}'),
                        child: CategoryMarker(category: p.category, size: 40)),
                    )),
                ],
                isEmpty: places.isEmpty,
                emptyMessage: 'No places found within 10km',
                listChild: RefreshIndicator(
                  onRefresh: () async => ref.invalidate(_nearbyDataProvider),
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: places.length,
                    itemBuilder: (_, i) => _PlaceTile(place: places[i]),
                  ),
                ),
              ),

              // ── Events tab ────────────────────────────
              _NearbyMapList(
                userLatLng: userLatLng,
                markers: [
                  Marker(
                    point: userLatLng,
                    width: 48, height: 48,
                    child: const Icon(Icons.my_location, color: Colors.red, size: 36),
                  ),
                  ...events.where((e) => e.lat != null && e.lng != null).map((e) =>
                    Marker(
                      point: LatLng(e.lat!, e.lng!),
                      width: 40, height: 40,
                      child: GestureDetector(
                        onTap: () => context.push('/event/${e.id}'),
                        child: CategoryMarker(category: e.category, isEvent: true, size: 40)),
                    )),
                ],
                isEmpty: events.isEmpty,
                emptyMessage: 'No upcoming events within 10km',
                listChild: RefreshIndicator(
                  onRefresh: () async => ref.invalidate(_nearbyDataProvider),
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: events.length,
                    itemBuilder: (_, i) => _EventTile(event: events[i]),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _NearbyMapList extends StatelessWidget {
  final LatLng userLatLng;
  final List<Marker> markers;
  final bool isEmpty;
  final String emptyMessage;
  final Widget listChild;
  const _NearbyMapList({
    required this.userLatLng, required this.markers,
    required this.isEmpty, required this.emptyMessage,
    required this.listChild,
  });

  @override
  Widget build(BuildContext context) {
    if (isEmpty) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.location_searching, size: 64, color: Colors.grey),
      const SizedBox(height: 16),
      Text(emptyMessage, style: const TextStyle(color: Colors.grey)),
    ]));
    }

    return Column(children: [
      SizedBox(
        height: 280,
        child: FlutterMap(
          options: MapOptions(initialCenter: userLatLng, initialZoom: 13),
          children: [
            TileLayer(
              urlTemplate: 'https://cartodb-basemaps-{s}.global.ssl.fastly.net/dark_all/{z}/{x}/{y}.png',
              subdomains: const ['a', 'b', 'c', 'd'],
              userAgentPackageName: 'com.example.habesha_spots',
            ),
            MarkerLayer(markers: markers),
          ],
        ),
      ),
      Expanded(child: listChild),
    ]);
  }
}

class _PlaceTile extends StatelessWidget {
  final Place place;
  const _PlaceTile({required this.place});
  @override
  Widget build(BuildContext context) => Card(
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
}

class _EventTile extends StatelessWidget {
  final Event event;
  const _EventTile({required this.event});
  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('EEE, MMM d • h:mm a');
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: event.coverImageUrl != null
            ? Image.network(event.coverImageUrl!, width: 56, height: 56, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(width: 56, height: 56,
                  color: AppTheme.primary.withValues(alpha: 0.1),
                  child: const Icon(Icons.event, color: AppTheme.primary)))
            : Container(width: 56, height: 56, color: AppTheme.primary.withValues(alpha: 0.1),
                child: const Icon(Icons.event, color: AppTheme.primary))),
        title: Text(event.title, style: const TextStyle(fontWeight: FontWeight.w700),
          maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(fmt.format(event.startsAt), style: const TextStyle(color: Colors.grey, fontSize: 12)),
          Text(
            [if (event.venueName != null) event.venueName!, if (event.city.isNotEmpty) event.city].join(', '),
            style: const TextStyle(color: Colors.grey, fontSize: 12),
            maxLines: 1, overflow: TextOverflow.ellipsis),
        ]),
        trailing: const Icon(Icons.chevron_right, color: Colors.grey),
        onTap: () => context.push('/event/${event.id}'),
      ),
    );
  }
}