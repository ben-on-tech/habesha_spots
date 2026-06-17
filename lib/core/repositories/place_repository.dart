import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../supabase_client.dart';
import '../models/place.dart';
import '../models/review.dart';
import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';

final placeRepoProvider = Provider((ref) => PlaceRepository());

class PlaceRepository {
  Future<List<Place>> getPlaces({String? category, String? query, int limit = 20, int offset = 0}) async {
    var q = supabase.from('places')
    .select('*, profiles!owner_id(display_name,avatar_url), claimed_by_profile:profiles!claimed_by(display_name,avatar_url)')
    .eq('status', 'approved');
if (category != null && category != 'all') q = q.eq('category', category);
if (query != null && query.isNotEmpty) q = q.ilike('name', '%$query%');
final data = await q.order('created_at', ascending: false).range(offset, offset + limit - 1);
    return data.map((j) => Place.fromJson(j)).toList();
  }

  Future<Place> getById(String id) async {
    final d = await supabase.from('places').select('*, profiles!owner_id(display_name,avatar_url), claimed_by_profile:profiles!claimed_by(display_name,avatar_url)').eq('id', id).single();
    return Place.fromJson(d);
  }

  Future<List<Place>> getMyPlaces() async {
    final uid = supabase.auth.currentUser!.id;
    final d = await supabase.from('places').select().eq('owner_id', uid).order('created_at', ascending: false);
    return d.map((j) => Place.fromJson(j)).toList();
  }

  Future<Place> createPlace(Map<String,dynamic> data) async {
    final d = await supabase.from('places').insert(data).select().single();
    return Place.fromJson(d);
  }

  Future<String> uploadCover(String placeId, File file) async {
    final path = '$placeId/${DateTime.now().millisecondsSinceEpoch}.jpg';
    await supabase.storage.from('place-photos').upload(path, file);
    return supabase.storage.from('place-photos').getPublicUrl(path);
  }
  Future<String> uploadCoverBytes(String placeId, List<int> bytes) async {
  final path = '$placeId/${DateTime.now().millisecondsSinceEpoch}.jpg';
  await supabase.storage.from('place-photos').uploadBinary(
    path, Uint8List.fromList(bytes),
    fileOptions: const FileOptions(contentType: 'image/jpeg'),
  );
  return supabase.storage.from('place-photos').getPublicUrl(path);
}
  Future<List<Review>> getReviews(String placeId) async {
    final d = await supabase.from('reviews').select('*, profiles!user_id(display_name,avatar_url)')
        .eq('place_id', placeId).order('created_at', ascending: false);
    return d.map((j) => Review.fromJson(j)).toList();
  }

  Future<Review?> getMyReview(String placeId) async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return null;
    final d = await supabase.from('reviews').select().eq('place_id', placeId).eq('user_id', uid).maybeSingle();
    return d != null ? Review.fromJson(d) : null;
  }

  Future<void> upsertReview(String placeId, int rating, String? body, {String? photoUrl}) async {
  final uid = supabase.auth.currentUser!.id;
  await supabase.from('reviews').upsert({
    'place_id': placeId,
    'user_id': uid,
    'rating': rating,
    'body': body,
    if (photoUrl != null) 'photo_url': photoUrl,
    'updated_at': DateTime.now().toIso8601String(),
  }, onConflict: 'place_id,user_id');
}
  Future<void> deleteReview(String reviewId) async {
    await supabase.from('reviews').delete().eq('id', reviewId);
  }

  Future<List<Map<String, dynamic>>> getPlacePhotos(String placeId) async {
  final data = await supabase
      .from('place_photos')
      .select()
      .eq('place_id', placeId)
      .order('created_at', ascending: false);
  return List<Map<String, dynamic>>.from(data);
}

Future<void> addPlacePhoto(String placeId, String url, {String category = 'highlight'}) async {
  await supabase.from('place_photos').insert({
    'place_id': placeId,
    'uploaded_by': supabase.auth.currentUser!.id,
    'url': url,
    'category': category,
  });
}

Future<void> deletePhoto(String photoId) async {
  await supabase.from('place_photos').delete().eq('id', photoId);
}
Future<List<Place>> getFeaturedPlaces({int limit = 5}) async {
  final data = await supabase
      .from('places')
      .select('*, profiles!owner_id(display_name,avatar_url), claimed_by_profile:profiles!claimed_by(display_name,avatar_url)')
      .eq('status', 'approved')
      .gte('review_count', 1)
      .order('avg_rating', ascending: false)
      .order('review_count', ascending: false)
      .limit(limit);
  return data.map((j) => Place.fromJson(j)).toList();
}
Future<String> uploadReviewPhoto(String placeId, List<int> bytes) async {
  final uid = supabase.auth.currentUser!.id;
  final path = 'reviews/$placeId/$uid/${DateTime.now().millisecondsSinceEpoch}.jpg';
  await supabase.storage.from('place-photos').uploadBinary(
    path, Uint8List.fromList(bytes),
    fileOptions: const FileOptions(contentType: 'image/jpeg'),
  );
  return supabase.storage.from('place-photos').getPublicUrl(path);
}
Future<List<Place>> getNearbyPlaces({required double lat, required double lng, double radiusKm = 10}) async {
  final data = await supabase.rpc('get_nearby_places', params: {
    'user_lat': lat,
    'user_lng': lng,
    'radius_km': radiusKm,
  });
  return (data as List).map((j) => Place.fromJson({
    ...j,
    'profiles': null,
    'claimed_by_profile': null,
  })).toList();
}
}
