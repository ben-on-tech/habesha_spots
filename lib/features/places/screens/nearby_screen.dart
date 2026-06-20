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
import '../../../core/utils/constants.dart';
import '../../../core/utils/error_messages.dart';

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
  String _placeCat = 'all';
  String _eventCat = 'all';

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
          Text(friendlyError(e, fallback: "Couldn't get your location. Make sure location is on, then try again."),
            style: const TextStyle(color: Colors.grey), textAlign: TextAlign.center),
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

          final filteredPlaces = _placeCat == 'all'
            ? places
            : places.where((p) => p.category == _placeCat).toList();
          final filteredEvents = _eventCat == 'all'
            ? events
            : events.where((e) => e.category == _eventCat).toList();

          return TabBarView(
            controller: _tabs,
            children: [
              // ── Places tab ────────────────────────────
              Column(children: [
                _CategoryFilterBar(
                  categories: AppConstants.placeCategories,
                  selected: _placeCat,
                  onSelected: (c) => setState(() => _placeCat = c),
                ),
                Expanded(child: _NearbyMapList(
                  userLatLng: userLatLng,
                  markers: [
                    Marker(
                      point: userLatLng,
                      width: 48, height: 48,
                      child: const Icon(Icons.my_location, color: Colors.red, size: 36),
                    ),
                    ...filteredPlaces.where((p) => p.lat != null && p.lng != null).map((p) =>
                      Marker(
                        point: LatLng(p.lat!, p.lng!),
                        width: 40, height: 40,
                        child: GestureDetector(
                          onTap: () => context.push('/place/${p.id}'),
                          child: CategoryMarker(category: p.category, size: 40)),
                      )),
                  ],
                  isEmpty: filteredPlaces.isEmpty,
                  emptyMessage: _placeCat == 'all'
                    ? 'No places found within 10km'
                    : 'No nearby places in this category',
                  listChild: RefreshIndicator(
                    onRefresh: () async => ref.invalidate(_nearbyDataProvider),
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: filteredPlaces.length,
                      itemBuilder: (_, i) => _PlaceTile(place: filteredPlaces[i]),
                    ),
                  ),
                )),
              ]),

              // ── Events tab ────────────────────────────
              Column(children: [
                _CategoryFilterBar(
                  categories: AppConstants.eventCategories,
                  selected: _eventCat,
                  onSelected: (c) => setState(() => _eventCat = c),
                ),
                Expanded(child: _NearbyMapList(
                  userLatLng: userLatLng,
                  markers: [
                    Marker(
                      point: userLatLng,
                      width: 48, height: 48,
                      child: const Icon(Icons.my_location, color: Colors.red, size: 36),
                    ),
                    ...filteredEvents.where((e) => e.lat != null && e.lng != null).map((e) =>
                      Marker(
                        point: LatLng(e.lat!, e.lng!),
                        width: 40, height: 40,
                        child: GestureDetector(
                          onTap: () => context.push('/event/${e.id}'),
                          child: CategoryMarker(category: e.category, isEvent: true, size: 40)),
                      )),
                  ],
                  isEmpty: filteredEvents.isEmpty,
                  emptyMessage: _eventCat == 'all'
                    ? 'No upcoming events within 10km'
                    : 'No nearby events in this category',
                  listChild: RefreshIndicator(
                    onRefresh: () async => ref.invalidate(_nearbyDataProvider),
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: filteredEvents.length,
                      itemBuilder: (_, i) => _EventTile(event: filteredEvents[i]),
                    ),
                  ),
                )),
              ]),
            ],
          );
        },
      ),
    );
  }
}

class _CategoryFilterBar extends StatelessWidget {
  final List<Map<String, String>> categories;
  final String selected;
  final ValueChanged<String> onSelected;
  const _CategoryFilterBar({
    required this.categories, required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final c = categories[i];
          final isSel = c['value'] == selected;
          return FilterChip(
            label: Text('${c['emoji']} ${c['label']}'),
            selected: isSel,
            showCheckmark: false,
            onSelected: (_) => onSelected(c['value']!),
            selectedColor: AppTheme.primary.withValues(alpha: 0.15),
            labelStyle: TextStyle(
              color: isSel ? AppTheme.primary : Colors.grey.shade700,
              fontWeight: isSel ? FontWeight.w700 : FontWeight.w500),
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