import 'package:equatable/equatable.dart';
class Review extends Equatable {
  final String id, placeId, userId;
  final int rating;
  final String? body;
  final DateTime createdAt;
  final Map<String,dynamic>? userProfile;
  const Review({required this.id, required this.placeId, required this.userId,
    required this.rating, this.body, required this.createdAt, this.userProfile});
  factory Review.fromJson(Map<String,dynamic> j) => Review(
    id: j['id'], placeId: j['place_id'], userId: j['user_id'],
    rating: j['rating'], body: j['body'],
    createdAt: DateTime.parse(j['created_at']),
    userProfile: j['profiles'],
  );
  @override List<Object?> get props => [id];
}
