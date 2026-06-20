
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../app/theme.dart';
import '../../../core/repositories/place_repository.dart';
import '../../../core/supabase_client.dart';
import '../../../core/utils/constants.dart';
import '../../../core/widgets/map_picker_screen.dart';
import '../../../core/widgets/latlng_fields.dart';
import '../../../core/utils/geocoding_service.dart';
import '../../../core/utils/error_messages.dart';
import 'package:latlong2/latlong.dart';
import '../../../features/admin/claims_screen.dart';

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
  final List<XFile> _gallery = [];
  static const int _maxGallery = 10;
  bool _loading = false;
  double? _lat;
  double? _lng;
  final _latCtrl = TextEditingController();
  final _lngCtrl = TextEditingController();
  bool _geocoding = false;
  bool _reverseLoading = false;

  void _setLatLng(double? lat, double? lng) {
    _lat = lat;
    _lng = lng;
    _latCtrl.text = lat?.toString() ?? '';
    _lngCtrl.text = lng?.toString() ?? '';
  }

  @override
  void dispose() {
    _name.dispose(); _desc.dispose(); _addr.dispose(); _city.dispose();
    _phone.dispose(); _web.dispose(); _latCtrl.dispose(); _lngCtrl.dispose();
    super.dispose();
  }

  Future<void> _openMapPicker({double? lat, double? lng}) async {
    final result = await Navigator.push<LatLng>(context,
      MaterialPageRoute(builder: (_) => MapPickerScreen(initialLat: lat, initialLng: lng)));
    if (result != null) {
      setState(() => _setLatLng(result.latitude, result.longitude));
      // Auto-fill address/city from the pin, but only fields the user left blank.
      _reverseFill(overwrite: false);
    }
  }

  /// Fills City/Address from the current coordinates via reverse geocoding.
  /// [overwrite] = true replaces existing text (explicit button tap); false
  /// only fills empty fields (auto after pinning).
  Future<void> _reverseFill({required bool overwrite}) async {
    if (_lat == null || _lng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pin a location or enter coordinates first.')));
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
      if (r!.city.isNotEmpty && (overwrite || _city.text.trim().isEmpty)) _city.text = r.city;
      if (r.address.isNotEmpty && (overwrite || _addr.text.trim().isEmpty)) _addr.text = r.address;
    });
  }

  Future<void> _locateFromAddress() async {
    if (_city.text.trim().isEmpty && _addr.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a city or address first.')));
      return;
    }
    setState(() => _geocoding = true);
    LatLng? found;
    try {
      found = await GeocodingService().geocode(
        address: _addr.text.trim(), city: _city.text.trim());
    } finally {
      if (mounted) setState(() => _geocoding = false);
    }
    if (!mounted) return;
    if (found == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Couldn\'t find that address — drop the pin manually.')));
      await _openMapPicker(lat: _lat, lng: _lng);
    } else {
      // Confirm-on-map: open the picker centered on the guess for the user to verify.
      await _openMapPicker(lat: found.latitude, lng: found.longitude);
    }
  }

  Future<void> _pickImage() async {
  final f = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 80);
  if (f != null) setState(() => _image = f);
}

  Future<void> _pickGallery() async {
    final files = await ImagePicker().pickMultiImage(imageQuality: 80);
    if (files.isEmpty) return;
    final remaining = _maxGallery - _gallery.length;
    if (remaining <= 0) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('You can add up to $_maxGallery gallery photos.')));
      }
      return;
    }
    setState(() => _gallery.addAll(files.take(remaining)));
    if (files.length > remaining && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Only the first $_maxGallery photos were added.')));
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final uid = supabase.auth.currentUser!.id;
      // Create place first to get ID
      final place = await ref.read(placeRepoProvider).createPlace({
        'owner_id': uid, 'name': _name.text.trim(),
        'description': _desc.text.isEmpty ? null : _desc.text.trim(),
        'category': _category, 'address': _addr.text.isEmpty ? null : _addr.text.trim(),
        'city': _city.text.trim(), 'phone': _phone.text.isEmpty ? null : _phone.text.trim(),
        'website': _web.text.isEmpty ? null : _web.text.trim(),
        if (_lat != null) 'lat': _lat,
        if (_lng != null) 'lng': _lng,
      });
      if (_image != null) {
        final bytes = await _image!.readAsBytes();
        final imageUrl = await ref.read(placeRepoProvider).uploadCoverBytes(place.id, bytes);
        await supabase.from('places').update({'cover_image_url': imageUrl}).eq('id', place.id);
      }
      // Gallery photos — best effort: the place is already created, so a failed
      // upload should not lose the listing. Count failures and warn instead.
      int failed = 0;
      for (final photo in _gallery) {
        try {
          final bytes = await photo.readAsBytes();
          final url = await ref.read(placeRepoProvider).uploadCoverBytes(place.id, bytes);
          await ref.read(placeRepoProvider).addPlacePhoto(place.id, url);
        } catch (_) {
          failed++;
        }
      }
      if (mounted) {
  ref.invalidate(pendingPlacesProvider);
  final msg = failed > 0
    ? '✅ Place submitted! ($failed photo${failed == 1 ? '' : 's'} failed to upload.)'
    : '✅ Place submitted! It will appear after admin approval.';
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(msg),
    backgroundColor: failed > 0 ? Colors.orange : AppTheme.primary));
  context.go('/');
}
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e)), backgroundColor: Colors.red));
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
  Text('Tap to add cover photo', 
    style: TextStyle(color: Colors.grey.shade600),
    textAlign: TextAlign.center,
    overflow: TextOverflow.ellipsis),
]) : null),
          ),
          const SizedBox(height: 20),

          // Gallery photos (optional, multi-select)
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Gallery Photos',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            Text('${_gallery.length}/$_maxGallery',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
          ]),
          const SizedBox(height: 8),
          SizedBox(
            height: 90,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _gallery.length + 1,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                if (i == 0) {
                  return GestureDetector(
                    onTap: _pickGallery,
                    child: Container(
                      width: 90, height: 90,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(12)),
                      child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(Icons.add_photo_alternate_outlined, color: Colors.grey),
                        SizedBox(height: 4),
                        Text('Add', style: TextStyle(color: Colors.grey, fontSize: 12)),
                      ]),
                    ),
                  );
                }
                final photo = _gallery[i - 1];
                return Stack(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(File(photo.path), width: 90, height: 90, fit: BoxFit.cover)),
                  Positioned(
                    top: 4, right: 4,
                    child: GestureDetector(
                      onTap: () => setState(() => _gallery.removeAt(i - 1)),
                      child: Container(
                        decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                        padding: const EdgeInsets.all(4),
                        child: const Icon(Icons.close, color: Colors.white, size: 14)))),
                ]);
              },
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
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _geocoding ? null : _locateFromAddress,
            icon: _geocoding
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.travel_explore, size: 18),
            label: Text(_geocoding ? 'Locating…' : 'Locate on map from address'),
          ),
          const SizedBox(height: 8),
GestureDetector(
  onTap: () => _openMapPicker(lat: _lat, lng: _lng),
  child: Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.grey.shade100,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: _lat != null ? AppTheme.primary : Colors.transparent)),
    child: Row(children: [
      Icon(Icons.map_outlined, color: _lat != null ? AppTheme.primary : Colors.grey),
      const SizedBox(width: 12),
      Expanded(child: Text(
        _lat != null ? '📍 Location pinned' : 'Pin location on map (optional)',
        style: TextStyle(color: _lat != null ? AppTheme.primary : Colors.grey, fontWeight: _lat != null ? FontWeight.w600 : null))),
      if (_lat != null) GestureDetector(
        onTap: () => setState(() => _setLatLng(null, null)),
        child: const Icon(Icons.close, color: Colors.grey, size: 18)),
    ]),
  ),
),
          const SizedBox(height: 12),
          Text('Or enter coordinates manually',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
          const SizedBox(height: 8),
          LatLngFields(
            latController: _latCtrl, lngController: _lngCtrl,
            onChanged: (lat, lng) { _lat = lat; _lng = lng; },
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _reverseLoading ? null : () => _reverseFill(overwrite: true),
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
