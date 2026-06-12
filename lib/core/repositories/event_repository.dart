import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../supabase_client.dart';
import '../models/event.dart';

final eventRepoProvider = Provider((ref) => EventRepository());

class EventRepository {
  Future<List<Event>> getEvents({String? category, bool upcomingOnly = true, int limit = 20, int offset = 0}) async {
    var q = supabase.from('events')
        .select('*, profiles!organizer_id(display_name,avatar_url), claimed_by_profile:profiles!claimed_by(display_name,avatar_url)')
        .eq('status', 'approved');
    if (category != null && category != 'all') q = q.eq('category', category);
    if (upcomingOnly) q = q.gte('starts_at', DateTime.now().toIso8601String());
    final data = await q.order('starts_at', ascending: true).range(offset, offset + limit - 1);
    return data.map((j) => Event.fromJson(j)).toList();
  }

  Future<Event> getById(String id) async {
    final d = await supabase.from('events')
        .select('*, profiles!organizer_id(display_name,avatar_url), claimed_by_profile:profiles!claimed_by(display_name,avatar_url)')
        .eq('id', id)
        .single();
    return Event.fromJson(d);
  }

  Future<List<Event>> getMyEvents() async {
    final uid = supabase.auth.currentUser!.id;
    final d = await supabase.from('events').select()
        .eq('organizer_id', uid)
        .order('created_at', ascending: false);
    return d.map((j) => Event.fromJson(j)).toList();
  }

  Future<Event> createEvent(Map<String, dynamic> data) async {
    final d = await supabase.from('events').insert(data).select().single();
    return Event.fromJson(d);
  }

  Future<String> uploadCoverBytes(String eventId, List<int> bytes) async {
    final path = '$eventId/${DateTime.now().millisecondsSinceEpoch}.jpg';
    await supabase.storage.from('event-covers').uploadBinary(
      path, Uint8List.fromList(bytes),
      fileOptions: const FileOptions(contentType: 'image/jpeg'),
    );
    return supabase.storage.from('event-covers').getPublicUrl(path);
  }
  Future<List<Event>> searchEvents({required String query, int limit = 20}) async {
  final data = await supabase
      .from('events')
      .select('*, profiles!organizer_id(display_name,avatar_url), claimed_by_profile:profiles!claimed_by(display_name,avatar_url)')
      .eq('status', 'approved')
      .ilike('title', '%$query%')
      .order('starts_at', ascending: true)
      .limit(limit);
  return data.map((j) => Event.fromJson(j)).toList();
}
Future<List<Event>> getFilteredEvents({
  String? category,
  DateTime? from,
  DateTime? to,
  int limit = 50,
}) async {
  var q = supabase
      .from('events')
      .select('*, profiles!organizer_id(display_name,avatar_url), claimed_by_profile:profiles!claimed_by(display_name,avatar_url)')
      .eq('status', 'approved');

  if (category != null) q = q.eq('category', category);
  if (from != null) q = q.gte('starts_at', from.toIso8601String());
  if (to != null) q = q.lte('starts_at', to.toIso8601String());

  final data = await q.order('starts_at', ascending: true).limit(limit);
  return data.map((j) => Event.fromJson(j)).toList();
}
Future<List<Event>> getNearbyEvents({required double lat, required double lng, double radiusKm = 10}) async {
  final data = await supabase.rpc('get_nearby_events', params: {
    'user_lat': lat,
    'user_lng': lng,
    'radius_km': radiusKm,
  });
  return (data as List).map((j) => Event.fromJson({
    ...j,
    'profiles': null,
    'claimed_by_profile': null,
  })).toList();
}
}