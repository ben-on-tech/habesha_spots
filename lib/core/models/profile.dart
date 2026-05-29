import 'package:equatable/equatable.dart';
class UserProfile extends Equatable {
  final String id, displayName, role;
  final String? avatarUrl, phone, bio;
  final DateTime createdAt;
  const UserProfile({required this.id, required this.displayName, required this.role,
    required this.createdAt, this.avatarUrl, this.phone, this.bio});
  factory UserProfile.fromJson(Map<String,dynamic> j) => UserProfile(
    id: j['id'], displayName: j['display_name'] ?? '',
    role: j['role'] ?? 'user', avatarUrl: j['avatar_url'],
    phone: j['phone'], bio: j['bio'],
    createdAt: DateTime.parse(j['created_at']),
  );
  bool get isAdmin => role == 'admin';
  bool get isBusinessOwner => role == 'business_owner' || isAdmin;
  bool get isOrganizer => role == 'organizer' || isAdmin;
  @override List<Object?> get props => [id];
}
