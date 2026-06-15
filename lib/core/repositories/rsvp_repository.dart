import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../supabase_client.dart';

final rsvpRepoProvider = Provider((ref) => RsvpRepository());

/// Live "going" count for an event, used by the GoingButton label.
final goingCountProvider =
    FutureProvider.autoDispose.family<int, String>((ref, eventId) async {
  return ref.read(rsvpRepoProvider).goingCount(eventId);
});

class RsvpRepository {
  Future<bool> isGoing(String eventId) async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return false;
    final data = await supabase
        .from('event_rsvps')
        .select('id')
        .eq('user_id', uid)
        .eq('event_id', eventId);
    return data.isNotEmpty;
  }

  Future<int> goingCount(String eventId) async {
    final data =
        await supabase.from('event_rsvps').select('id').eq('event_id', eventId);
    return data.length;
  }

  Future<void> rsvp(String eventId) async {
    final uid = supabase.auth.currentUser!.id;
    // Check first to avoid 409 on the unique(user_id, event_id) constraint.
    if (await isGoing(eventId)) return;
    await supabase.from('event_rsvps').insert({
      'user_id': uid,
      'event_id': eventId,
    });
  }

  Future<void> removeRsvp(String eventId) async {
    final uid = supabase.auth.currentUser!.id;
    await supabase
        .from('event_rsvps')
        .delete()
        .eq('user_id', uid)
        .eq('event_id', eventId);
  }
}
