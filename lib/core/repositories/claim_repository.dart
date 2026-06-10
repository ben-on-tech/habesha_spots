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

  final place = await supabase.from('places').select('owner_id, name').eq('id', placeId).single();
  final profile = await supabase.from('profiles').select('fcm_token').eq('id', place['owner_id']).single();
  final ownerToken = profile['fcm_token'];

  // Notify owner
  if (ownerToken != null) {
    await supabase.functions.invoke('send-notification', body: {
      'tokens': [ownerToken],
      'userIds': [place['owner_id']],
      'title': status == 'approved' ? '✅ Place Approved!' : '❌ Place Rejected',
      'body': status == 'approved'
        ? '${place['name']} is now live on DSpot!'
        : '${place['name']} was not approved. Please review and resubmit.',
      'type': status == 'approved' ? 'place_approved' : 'place_rejected',
      'placeId': placeId,
    });
  }

  // Notify all users about new place
  if (status == 'approved') {
    final profiles = await supabase
        .from('profiles')
        .select('id, fcm_token')
        .not('fcm_token', 'is', null)
        .neq('id', place['owner_id']);
    final tokens = (profiles as List).map((p) => p['fcm_token'] as String).toList();
    final userIds = (profiles as List).map((p) => p['id'] as String).toList();
    if (tokens.isNotEmpty) {
      await supabase.functions.invoke('send-notification', body: {
        'tokens': tokens,
        'userIds': userIds,
        'title': '📍 New Place on DSpot!',
        'body': '${place['name']} just joined DSpot. Check it out!',
        'type': 'new_place',
        'placeId': placeId,
      });
    }
  }
}

Future<void> updateEventStatus(String eventId, String status) async {
  await supabase.from('events').update({'status': status}).eq('id', eventId);

  final event = await supabase.from('events').select('organizer_id, title').eq('id', eventId).single();
  final profile = await supabase.from('profiles').select('fcm_token').eq('id', event['organizer_id']).single();
  final organizerToken = profile['fcm_token'];

  if (organizerToken != null) {
    await supabase.functions.invoke('send-notification', body: {
      'tokens': [organizerToken],
      'userIds': [event['organizer_id']],
      'title': status == 'approved' ? '✅ Event Approved!' : '❌ Event Rejected',
      'body': status == 'approved'
        ? '${event['title']} is now live on DSpot!'
        : '${event['title']} was not approved. Please review and resubmit.',
      'type': status == 'approved' ? 'event_approved' : 'event_rejected',
      'eventId': eventId,
    });
  }

  if (status == 'approved') {
    final profiles = await supabase
        .from('profiles')
        .select('id, fcm_token')
        .not('fcm_token', 'is', null)
        .neq('id', event['organizer_id']);
    final tokens  = (profiles as List).map((p) => p['fcm_token'] as String).toList();
    final userIds = (profiles as List).map((p) => p['id'] as String).toList();
    if (tokens.isNotEmpty) {
      await supabase.functions.invoke('send-notification', body: {
        'tokens': tokens,
        'userIds': userIds,
        'title': '🎉 New Event on DSpot!',
        'body': '${event['title']} is happening soon. Check it out!',
        'type': 'new_event',
        'eventId': eventId,
      });
    }
  }
}

Future<void> approveClaim(String claimId, {String? placeId, String? eventId, required String claimantId}) async {
  await supabase.from('claims').update({'status': 'approved'}).eq('id', claimId);
  if (placeId != null) {
    await supabase.from('places').update({'claimed_by': claimantId}).eq('id', placeId);
  }
  if (eventId != null) {
    await supabase.from('events').update({'claimed_by': claimantId}).eq('id', eventId);
  }

  final profile = await supabase.from('profiles').select('fcm_token').eq('id', claimantId).single();
  final token = profile['fcm_token'];
  if (token == null) return;

  String targetName = 'your listing';
  String? targetPlaceId;
  String? targetEventId;

  if (placeId != null) {
    final place = await supabase.from('places').select('name').eq('id', placeId).single();
    targetName = place['name'];
    targetPlaceId = placeId;
  } else if (eventId != null) {
    final event = await supabase.from('events').select('title').eq('id', eventId).single();
    targetName = event['title'];
    targetEventId = eventId;
  }

  await supabase.functions.invoke('send-notification', body: {
    'tokens': [token],
    'userIds': [claimantId],
    'title': '✅ Claim Approved!',
    'body': 'You are now the official owner of $targetName on DSpot!',
    'type': 'claim_approved',
    if (targetPlaceId != null) 'placeId': targetPlaceId,
    if (targetEventId != null) 'eventId': targetEventId,
  });
}

}