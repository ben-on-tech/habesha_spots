import 'package:equatable/equatable.dart';

class Place extends Equatable {
  final String id, ownerId, name, category, city, status;
  final String? description, address, phone, website, coverImageUrl;
  final String? claimedBy;
  final double? lat, lng, avgRating;
  final int reviewCount;
  final DateTime createdAt;
  final Map<String, dynamic>? ownerProfile;
  final Map<String, dynamic>? claimedByProfile;

  const Place({
    required this.id, required this.ownerId, required this.name,
    required this.category, required this.city, required this.status,
    this.description, this.address, this.phone, this.website,
    this.coverImageUrl, this.claimedBy, this.lat, this.lng,
    this.avgRating, required this.reviewCount, required this.createdAt,
    this.ownerProfile, this.claimedByProfile,
  });

  factory Place.fromJson(Map<String, dynamic> j) => Place(
    id: j['id'], ownerId: j['owner_id'], name: j['name'],
    category: j['category'], city: j['city'] ?? '', status: j['status'],
    description: j['description'], address: j['address'],
    phone: j['phone'], website: j['website'],
    coverImageUrl: j['cover_image_url'],
    claimedBy: j['claimed_by'],
    lat: (j['lat'] as num?)?.toDouble(),
    lng: (j['lng'] as num?)?.toDouble(),
    avgRating: (j['avg_rating'] as num?)?.toDouble() ?? 0.0,
    reviewCount: j['review_count'] ?? 0,
    createdAt: DateTime.parse(j['created_at']),
    ownerProfile: j['profiles'],
    claimedByProfile: j['claimed_by_profile'],
  );

  @override List<Object?> get props => [id];
}