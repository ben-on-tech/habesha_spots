
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../supabase_client.dart';
import '../models/profile.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';

final profileRepoProvider = Provider((ref) => ProfileRepository());

class ProfileRepository {
  Future<UserProfile> getProfile(String id) async {
    final d = await supabase.from('profiles').select().eq('id', id).single();
    return UserProfile.fromJson(d);
  }

  Future<UserProfile> getMyProfile() async {
    return getProfile(supabase.auth.currentUser!.id);
  }

  Future<void> updateProfile(Map<String,dynamic> data) async {
    final uid = supabase.auth.currentUser!.id;
    await supabase.from('profiles').update({...data, 'updated_at': DateTime.now().toIso8601String()}).eq('id', uid);
  }

  Future<void> updateRole(String role) async {
    final uid = supabase.auth.currentUser!.id;
    await supabase.from('profiles').update({'role': role}).eq('id', uid);
  }

 Future<String> uploadAvatar(XFile file) async {
  final uid = supabase.auth.currentUser!.id;
  final path = '$uid/avatar.jpg';
  final bytes = await file.readAsBytes();
  await supabase.storage.from('avatars').uploadBinary(
    path, bytes,
    fileOptions: const FileOptions(upsert: true, contentType: 'image/jpeg'),
  );
  return supabase.storage.from('avatars').getPublicUrl(path);
}
}
