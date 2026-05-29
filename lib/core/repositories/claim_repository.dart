import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../supabase_client.dart';

final claimRepoProvider = Provider((ref) => ClaimRepository());

class ClaimRepository {
  Future<void> submitClaim({
    String? placeId,
    String? eventId,
    required String message,
  }) async {
    final uid = supabase.auth.currentUser!.id;
    await supabase.from('claims').insert({
      'claimant_id': uid,
      if (placeId != null) 'place_id': placeId,
      if (eventId != null) 'event_id': eventId,
      'message': message,
    });
  }

  Future<bool> hasExistingClaim({String? placeId, String? eventId}) async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return false;
    var q = supabase.from('claims').select('id').eq('claimant_id', uid);
    if (placeId != null) q = q.eq('place_id', placeId);
    if (eventId != null) q = q.eq('event_id', eventId);
    final data = await q;
    return data.isNotEmpty;
  }

  Future<List<Map<String, dynamic>>> getPendingClaims() async {
    final data = await supabase
        .from('claims')
        .select('*, claimant:profiles!claimant_id(display_name,avatar_url,phone), places(name), events(title)')
        .eq('status', 'pending')
        .order('created_at', ascending: true);
    return List<Map<String, dynamic>>.from(data);
  }

  Future<void> approveClaim(String claimId, {String? placeId, String? eventId, required String claimantId}) async {
    await supabase.from('claims').update({'status': 'approved'}).eq('id', claimId);
    if (placeId != null) {
      await supabase.from('places').update({'claimed_by': claimantId}).eq('id', placeId);
    }
    if (eventId != null) {
      await supabase.from('events').update({'claimed_by': claimantId}).eq('id', eventId);
    }
  }

  Future<void> rejectClaim(String claimId) async {
    await supabase.from('claims').update({'status': 'rejected'}).eq('id', claimId);
  }

  Future<List<Map<String, dynamic>>> getPendingPlaces() async {
    final data = await supabase
        .from('places')
        .select('*, profiles!owner_id(display_name, avatar_url, phone)')
        .eq('status', 'pending')
        .order('created_at', ascending: true);
    return List<Map<String, dynamic>>.from(data);
  }

  Future<List<Map<String, dynamic>>> getPendingEvents() async {
    final data = await supabase
        .from('events')
        .select('*, profiles!organizer_id(display_name, avatar_url, phone)')
        .eq('status', 'pending')
        .order('created_at', ascending: true);
    return List<Map<String, dynamic>>.from(data);
  }

  Future<void> updatePlaceStatus(String placeId, String status) async {
    await supabase.from('places').update({'status': status}).eq('id', placeId);
  }

  Future<void> updateEventStatus(String eventId, String status) async {
    await supabase.from('events').update({'status': status}).eq('id', eventId);
  }
}