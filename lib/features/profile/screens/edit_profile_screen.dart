import 'package:flutter/material.dart';
import '../../../core/utils/error_messages.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../app/theme.dart';
import '../../../core/repositories/profile_repository.dart';
import 'profile_screen.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});
  @override ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _name  = TextEditingController();
  final _phone = TextEditingController();
  final _bio   = TextEditingController();
  XFile? _image;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await ref.read(profileRepoProvider).getMyProfile();
    _name.text  = p.displayName;
    _phone.text = p.phone ?? '';
    _bio.text   = p.bio ?? '';
  }

  
Future<void> _pickImage() async {
  final f = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 80);
  if (f != null) setState(() => _image = f);
}

  Future<void> _save() async {
    setState(() => _loading = true);
    try {
      String? avatarUrl;
      if (_image != null) avatarUrl = await ref.read(profileRepoProvider).uploadAvatar(_image!);
      await ref.read(profileRepoProvider).updateProfile({
        'display_name': _name.text.trim(),
        'phone': _phone.text.isEmpty ? null : _phone.text.trim(),
        'bio': _bio.text.isEmpty ? null : _bio.text.trim(),
        if (avatarUrl != null) 'avatar_url': avatarUrl,
      });
      ref.invalidate(profileProvider);
      if (mounted) { context.pop(); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated!'))); }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e)), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Profile')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Center(child: GestureDetector(
          onTap: _pickImage,
          child: Stack(children: [
            CircleAvatar(radius: 52,
              backgroundImage: _image != null ? NetworkImage(_image!.path) : null,
              backgroundColor: AppTheme.primary.withValues(alpha: 0.2),
              child: _image == null ? const Icon(Icons.person, size: 52, color: AppTheme.primary) : null),
            Positioned(bottom: 0, right: 0, child: Container(
              width: 32, height: 32,
              decoration: const BoxDecoration(color: AppTheme.primary, shape: BoxShape.circle),
              child: const Icon(Icons.camera_alt, color: Colors.white, size: 18))),
          ]),
        )),
        const SizedBox(height: 24),
        TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'Display Name', prefixIcon: Icon(Icons.person_outline))),
        const SizedBox(height: 12),
        TextFormField(controller: _phone, keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'Phone Number', prefixIcon: Icon(Icons.phone_outlined))),
        const SizedBox(height: 12),
        TextFormField(controller: _bio, maxLines: 3,
          decoration: const InputDecoration(labelText: 'Bio', prefixIcon: Icon(Icons.info_outline))),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: _loading ? null : _save,
          child: _loading ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                         : const Text('Save Changes'),
        ),
      ]),
    );
  }
}
