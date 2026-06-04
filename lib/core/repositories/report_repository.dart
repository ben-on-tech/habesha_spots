import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../supabase_client.dart';

final reportRepoProvider = Provider((ref) => ReportRepository());

class ReportRepository {
  Future<void> reportPlace(String placeId, String reason) async {
    final uid = supabase.auth.currentUser!.id;
    await supabase.from('reports').insert({
      'reporter_id': uid,
      'type': 'place',
      'place_id': placeId,
      'reason': reason,
    });
  }

  Future<void> reportEvent(String eventId, String reason) async {
    final uid = supabase.auth.currentUser!.id;
    await supabase.from('reports').insert({
      'reporter_id': uid,
      'type': 'event',
      'event_id': eventId,
      'reason': reason,
    });
  }

  Future<void> reportReview(String reviewId, String reason) async {
    final uid = supabase.auth.currentUser!.id;
    await supabase.from('reports').insert({
      'reporter_id': uid,
      'type': 'review',
      'review_id': reviewId,
      'reason': reason,
    });
  }

  Future<List<Map<String, dynamic>>> getPendingReports() async {
  final data = await supabase
      .from('reports')
      .select('*, reporter:profiles!reporter_id(display_name), places(name), events(title), reviews(id, body, rating, place_id)')
      .eq('status', 'pending')
      .order('created_at', ascending: true);
  return List<Map<String, dynamic>>.from(data);
}

  Future<void> dismissReport(String reportId) async {
    await supabase.from('reports').update({'status': 'dismissed'}).eq('id', reportId);
  }

  Future<void> markReviewed(String reportId) async {
    await supabase.from('reports').update({'status': 'reviewed'}).eq('id', reportId);
  }
  Future<void> deleteReportedPlace(String reportId, String placeId) async {
  await supabase.from('places').delete().eq('id', placeId);
  await supabase.from('reports').update({'status': 'reviewed'}).eq('id', reportId);
}

Future<void> deleteReportedEvent(String reportId, String eventId) async {
  await supabase.from('events').delete().eq('id', eventId);
  await supabase.from('reports').update({'status': 'reviewed'}).eq('id', reportId);
}

Future<void> deleteReportedReview(String reportId, String reviewId) async {
  await supabase.from('reviews').delete().eq('id', reviewId);
  await supabase.from('reports').update({'status': 'reviewed'}).eq('id', reportId);
}
}