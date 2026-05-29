
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../app/theme.dart';
import '../../../core/repositories/place_repository.dart';
import '../../../core/supabase_client.dart';
import '../../../core/utils/constants.dart';

class CreatePlaceScreen extends ConsumerStatefulWidget {
  const CreatePlaceScreen({super.key});
  @override ConsumerState<CreatePlaceScreen> createState() => _CreatePlaceScreenState();
}

class _CreatePlaceScreenState extends ConsumerState<CreatePlaceScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name   = TextEditingController();
  final _desc   = TextEditingController();
  final _addr   = TextEditingController();
  final _city   = TextEditingController();
  final _phone  = TextEditingController();
  final _web    = TextEditingController();
  String _category = 'food';
  XFile? _image;
  bool _loading = false;

  Future<void> _pickImage() async {
  final f = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 80);
  if (f != null) setState(() => _image = f);
}

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final uid = supabase.auth.currentUser!.id;
      String? imageUrl;
      // Create place first to get ID
      final place = await ref.read(placeRepoProvider).createPlace({
        'owner_id': uid, 'name': _name.text.trim(),
        'description': _desc.text.isEmpty ? null : _desc.text.trim(),
        'category': _category, 'address': _addr.text.isEmpty ? null : _addr.text.trim(),
        'city': _city.text.trim(), 'phone': _phone.text.isEmpty ? null : _phone.text.trim(),
        'website': _web.text.isEmpty ? null : _web.text.trim(),
      });
      if (_image != null) {
        final bytes = await _image!.readAsBytes();
        final imageUrl = await ref.read(placeRepoProvider).uploadCoverBytes(place.id, bytes);
        await supabase.from('places').update({'cover_image_url': imageUrl}).eq('id', place.id);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('✅ Place submitted! It will appear after admin approval.'),
          backgroundColor: AppTheme.primary));
        context.go('/');
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add a Place')),
      body: Form(
        key: _formKey,
        child: ListView(padding: const EdgeInsets.all(20), children: [
          // Image picker
          GestureDetector(
            onTap: _pickImage,
            child: Container(height: 180,
              decoration: BoxDecoration(
                color: Colors.grey.shade200, borderRadius: BorderRadius.circular(16),
                image: _image != null ? DecorationImage(image: NetworkImage(_image!.path), fit: BoxFit.cover) : null),
              child: _image == null ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.add_photo_alternate, size: 48, color: Colors.grey),
                const SizedBox(height: 8),
                Text('Tap to add cover photo', style: TextStyle(color: Colors.grey.shade600)),
              ]) : null),
          ),
          const SizedBox(height: 20),

          TextFormField(controller: _name, decoration: const InputDecoration(labelText: 'Place Name *'),
            validator: (v) => v!.isEmpty ? 'Required' : null),
          const SizedBox(height: 12),

          DropdownButtonFormField<String>(
            initialValue: _category,
            decoration: const InputDecoration(labelText: 'Category *'),
            items: AppConstants.placeCategories.where((c) => c['value'] != 'all').map((c) =>
              DropdownMenuItem(value: c['value'], child: Text('${c['emoji']} ${c['label']}'))).toList(),
            onChanged: (v) => setState(() => _category = v!),
          ),
          const SizedBox(height: 12),

          TextFormField(controller: _desc, maxLines: 3, decoration: const InputDecoration(labelText: 'Description')),
          const SizedBox(height: 12),

          TextFormField(controller: _city, decoration: const InputDecoration(labelText: 'City *', prefixIcon: Icon(Icons.location_city)),
            validator: (v) => v!.isEmpty ? 'Required' : null),
          const SizedBox(height: 12),

          TextFormField(controller: _addr, decoration: const InputDecoration(labelText: 'Address', prefixIcon: Icon(Icons.location_on_outlined))),
          const SizedBox(height: 12),

          TextFormField(controller: _phone, keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Phone Number', prefixIcon: Icon(Icons.phone_outlined))),
          const SizedBox(height: 12),

          TextFormField(controller: _web, keyboardType: TextInputType.url,
            decoration: const InputDecoration(labelText: 'Website', prefixIcon: Icon(Icons.language))),
          const SizedBox(height: 24),

          ElevatedButton(
            onPressed: _loading ? null : _submit,
            child: _loading ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                           : const Text('Submit for Review'),
          ),
          const SizedBox(height: 12),
          Text('Your listing will be reviewed before going live.', textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
        ]),
      ),
    );
  }
}
