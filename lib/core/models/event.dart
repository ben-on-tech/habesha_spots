import 'package:equatable/equatable.dart';
class Event extends Equatable {
  final String id, organizerId, title, category, city, status;
  final String? description, coverImageUrl, venueName, address, registrationUrl, priceLabel;
  final double? lat, lng;
  final DateTime startsAt, createdAt;
  final DateTime? endsAt;
  final bool isFree;
  final String? claimedBy;
  final Map<String, dynamic>? claimedByProfile;
  final Map<String,dynamic>? organizerProfile;
  
  const Event({required this.id, required this.organizerId, required this.title,
    required this.category, required this.city, required this.status,
    required this.startsAt, required this.createdAt, required this.isFree,
    this.description, this.coverImageUrl, this.venueName, this.address,
    this.registrationUrl, this.priceLabel, this.lat, this.lng,
    this.endsAt, this.organizerProfile ,this.claimedBy, this.claimedByProfile,});

  factory Event.fromJson(Map<String,dynamic> j) => Event(
    id: j['id'], organizerId: j['organizer_id'], title: j['title'],
    category: j['category'], city: j['city'] ?? '', status: j['status'],
    description: j['description'], coverImageUrl: j['cover_image_url'],
    venueName: j['venue_name'], address: j['address'],
    registrationUrl: j['registration_url'], priceLabel: j['price_label'],
    lat: (j['lat'] as num?)?.toDouble(), lng: (j['lng'] as num?)?.toDouble(),
    startsAt: DateTime.parse(j['starts_at']),
    endsAt: j['ends_at'] != null ? DateTime.parse(j['ends_at']) : null,
    isFree: j['is_free'] ?? true,
    createdAt: DateTime.parse(j['created_at']),
    organizerProfile: j['profiles'],claimedBy: j['claimed_by'],
claimedByProfile: j['claimed_by_profile'],
  );

  Map<String,dynamic> toInsert() => {
    'organizer_id': organizerId, 'title': title, 'description': description,
    'category': category, 'venue_name': venueName, 'address': address,
    'city': city, 'lat': lat, 'lng': lng,
    'starts_at': startsAt.toIso8601String(), 'ends_at': endsAt?.toIso8601String(),
    'registration_url': registrationUrl, 'is_free': isFree,
    'price_label': priceLabel, 'cover_image_url': coverImageUrl,
  };

  bool get isUpcoming => startsAt.isAfter(DateTime.now());
  @override List<Object?> get props => [id];
}
