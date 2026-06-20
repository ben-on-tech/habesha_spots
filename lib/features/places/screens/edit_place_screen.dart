import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../app/theme.dart';
import '../../../core/repositories/place_repository.dart';
import '../../../core/supabase_client.dart';
import '../../../core/utils/constants.dart';
import '../../../core/utils/geocoding_service.dart';
import '../../../core/utils/error_messages.dart';
import '../../../core/widgets/latlng_fields.dart';
import 'place_detail_screen.dart';

class EditPlaceScreen extends ConsumerStatefulWidget {
  final String placeId;
  const EditPlaceScreen({super.key, required this.placeId});
  @override
  ConsumerState<EditPlaceScreen> createState() => _EditPlaceScreenState();
}

class _EditPlaceScreenState extends ConsumerState<EditPlaceScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name    = TextEditingController();
  final _desc    = TextEditingController();
  final _addr    = TextEditingController();
  final _city    = TextEditingController();
  final _phone   = TextEditingController();
  final _web     = TextEditingController();
  String _category = 'food';
  String? _coverImageUrl;
  XFile? _newImage;
  double? _lat;
  double? _lng;
  final _latCtrl = TextEditingController();
  final _lngCtrl = TextEditingController();
  bool _loading = false;
  bool _loadingData = true;
  bool _reverseLoading = false;

  @override
  void dispose() {
    _name.dispose(); _desc.dispose(); _addr.dispose(); _city.dispose();
    _phone.dispose(); _web.dispose(); _latCtrl.dispose(); _lngCtrl.dispose();
    super.dispose();
  }

  Future<void> _reverseFill() async {
    if (_lat == null || _lng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter coordinates first.')));
      return;
    }
    setState(() => _reverseLoading = true);
    ReverseGeocodeResult? r;
    try {
      r = await GeocodingService().reverseGeocode(_lat!, _lng!);
    } finally {
      if (mounted) setState(() => _reverseLoading = false);
    }
    if (!mounted || r == null) return;
    setState(() {
      if (r!.city.isNotEmpty) _city.text = r.city;
      if (r.address.isNotEmpty) _addr.text = r.address;
    });
  }

  @override
  void initState() {
    super.initState();
    _loadPlace();
  }

  Future<void> _loadPlace() async {
    final place = await ref.read(placeRepoProvider).getById(widget.placeId);
    setState(() {
      _name.text  = place.name;
      _desc.text  = place.description ?? '';
      _addr.text  = place.address ?? '';
      _city.text  = place.city;
      _phone.text = place.phone ?? '';
      _web.text   = place.website ?? '';
      _category   = place.category;
      _coverImageUrl = place.coverImageUrl;
      _lat = place.lat;
      _lng = place.lng;
      _latCtrl.text = place.lat?.toString() ?? '';
      _lngCtrl.text = place.lng?.toString() ?? '';
      _loadingData = false;
    });
  }

  Future<void> _pickImage() async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (f != null) setState(() => _newImage = f);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      String? imageUrl = _coverImageUrl;
      if (_newImage != null) {
        final bytes = await _newImage!.readAsBytes();
        imageUrl = await ref.read(placeRepoProvider).uploadCoverBytes(widget.placeId, bytes);
      }
      await supabase.from('places').update({
        'name': _name.text.trim(),
        'description': _desc.text.isEmpty ? null : _desc.text.trim(),
        'category': _category,
        'address': _addr.text.isEmpty ? null : _addr.text.trim(),
        'city': _city.text.trim(),
        'phone': _phone.text.isEmpty ? null : _phone.text.trim(),
        'website': _web.text.isEmpty ? null : _web.text.trim(),
        'cover_image_url': imageUrl,
        'lat': _lat,
        'lng': _lng,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', widget.placeId);

      ref.invalidate(placeDetailProvider(widget.placeId));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('✅ Place updated!'), backgroundColor: AppTheme.primary));
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(friendlyError(e)), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingData) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Place')),
      body: Form(
        key: _formKey,
        child: ListView(padding: const EdgeInsets.all(20), children: [
          GestureDetector(
            onTap: _pickImage,
            child: Container(
              height: 180,
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                borderRadius: BorderRadius.circular(16),
                image: _newImage != null
                  ? DecorationImage(image: NetworkImage(_newImage!.path), fit: BoxFit.cover)
                  : _coverImageUrl != null
                    ? DecorationImage(image: NetworkImage(_coverImageUrl!), fit: BoxFit.cover)
                    : null,
              ),
              child: (_newImage == null && _coverImageUrl == null)
                ? const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.add_photo_alternate, size: 48, color: Colors.grey),
                    SizedBox(height: 8),
                    Text('Tap to change cover photo', style: TextStyle(color: Colors.grey)),
                  ])
                : Align(alignment: Alignment.bottomRight, child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Container(
                      decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                      padding: const EdgeInsets.all(6),
                      child: const Icon(Icons.edit, color: Colors.white, size: 16)))),
            ),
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
          Text('Location coordinates (optional)',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
          const SizedBox(height: 8),
          LatLngFields(
            latController: _latCtrl, lngController: _lngCtrl,
            onChanged: (lat, lng) { _lat = lat; _lng = lng; },
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _reverseLoading ? null : _reverseFill,
            icon: _reverseLoading
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.my_location, size: 18),
            label: Text(_reverseLoading ? 'Finding address…' : 'Fill address from location'),
          ),
          const SizedBox(height: 12),
          TextFormField(controller: _phone, keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Phone Number', prefixIcon: Icon(Icons.phone_outlined))),
          const SizedBox(height: 12),
          TextFormField(controller: _web, keyboardType: TextInputType.url,
            decoration: const InputDecoration(labelText: 'Website', prefixIcon: Icon(Icons.language))),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _loading ? null : _save,
            child: _loading
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : const Text('Save Changes'),
          ),
          const SizedBox(height: 32),
        ]),
      ),
    );
  }
}