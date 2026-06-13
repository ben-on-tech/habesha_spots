import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../supabase_client.dart';

final bookmarkRepoProvider = Provider((ref) => BookmarkRepository());

class BookmarkRepository {
  Future<bool> isBookmarked({String? placeId, String? eventId}) async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return false;
    var q = supabase.from('bookmarks').select('id').eq('user_id', uid);
    if (placeId != null) q = q.eq('place_id', placeId);
    if (eventId != null) q = q.eq('event_id', eventId);
    final data = await q;
    return data.isNotEmpty;
  }

  Future<void> bookmark({String? placeId, String? eventId}) async {
    final uid = supabase.auth.currentUser!.id;
    // Check first to avoid 409
    final already = await isBookmarked(placeId: placeId, eventId: eventId);
    if (already) return;
    await supabase.from('bookmarks').insert({
      'user_id': uid,
      if (placeId != null) 'place_id': placeId,
      if (eventId != null) 'event_id': eventId,
    });
  }

  Future<void> removeBookmark({String? placeId, String? eventId}) async {
    final uid = supabase.auth.currentUser!.id;
    var q = supabase.from('bookmarks').delete().eq('user_id', uid);
    if (placeId != null) q = q.eq('place_id', placeId);
    if (eventId != null) q = q.eq('event_id', eventId);
    await q;
  }

  Future<void> clearAllPlaces() async {
    final uid = supabase.auth.currentUser!.id;
    await supabase
        .from('bookmarks')
        .delete()
        .eq('user_id', uid)
        .not('place_id', 'is', null);
  }

  Future<void> clearAllEvents() async {
    final uid = supabase.auth.currentUser!.id;
    await supabase
        .from('bookmarks')
        .delete()
        .eq('user_id', uid)
        .not('event_id', 'is', null);
  }

  Future<List<Map<String, dynamic>>> getSavedPlaces() async {
    final uid = supabase.auth.currentUser!.id;
    final data = await supabase
        .from('bookmarks')
        .select('*, places(*, profiles!owner_id(display_name,avatar_url))')
        .eq('user_id', uid)
        .not('place_id', 'is', null)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(data);
  }

  Future<List<Map<String, dynamic>>> getSavedEvents() async {
    final uid = supabase.auth.currentUser!.id;
    final data = await supabase
        .from('bookmarks')
        .select('*, events(*, profiles!organizer_id(display_name,avatar_url))')
        .eq('user_id', uid)
        .not('event_id', 'is', null)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(data);
  }
}