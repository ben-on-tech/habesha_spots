import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import '../../../core/utils/error_messages.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../app/theme.dart';
import '../../../core/repositories/event_repository.dart';
import '../../../core/supabase_client.dart';
import '../../../core/utils/constants.dart';
import '../../../core/widgets/map_picker_screen.dart';
import '../../../core/widgets/latlng_fields.dart';
import '../../../core/utils/geocoding_service.dart';

import 'package:latlong2/latlong.dart';
import '../../../features/admin/claims_screen.dart';

class CreateEventScreen extends ConsumerStatefulWidget {
  const CreateEventScreen({super.key});
  @override ConsumerState<CreateEventScreen> createState() => _CreateEventScreenState();
}

class _CreateEventScreenState extends ConsumerState<CreateEventScreen> {
  final _formKey   = GlobalKey<FormState>();
  final _title     = TextEditingController();
  final _desc      = TextEditingController();
  final _venue     = TextEditingController();
  final _addr      = TextEditingController();
  final _city      = TextEditingController();
  final _regUrl    = TextEditingController();
  final _price     = TextEditingController();
  String _category = 'music';
  bool _isFree = true;
  DateTime? _startsAt;
  DateTime? _endsAt;
  XFile? _image;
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
    _title.dispose(); _desc.dispose(); _venue.dispose(); _addr.dispose();
    _city.dispose(); _regUrl.dispose(); _price.dispose();
    _latCtrl.dispose(); _lngCtrl.dispose();
    super.dispose();
  }

  Future<void> _openMapPicker({double? lat, double? lng}) async {
    final result = await Navigator.push<LatLng>(context,
      MaterialPageRoute(builder: (_) => MapPickerScreen(initialLat: lat, initialLng: lng)));
    if (result != null) {
      setState(() => _setLatLng(result.latitude, result.longitude));
      _reverseFill(overwrite: false);
    }
  }

  /// Fills City/Address from the current coordinates via reverse geocoding.
  /// [overwrite] true replaces existing text (button tap); false fills only
  /// empty fields (auto after pinning).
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

  Future<void> _pickDate(bool isStart) async {
    final d = await showDatePicker(
      context: context, initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365)));
    if (d == null) return;
    if (!mounted) return;
    final t = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 18, minute: 0));
    if (t == null) return;
    final dt = DateTime(d.year, d.month, d.day, t.hour, t.minute);
    setState(() => isStart ? _startsAt = dt : _endsAt = dt);
  }

  Future<void> _pickImage() async {
  final f = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 80);
  if (f != null) setState(() => _image = f);
}

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_startsAt == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please pick a start date & time')));
      return;
    }
    setState(() => _loading = true);
    try {
      final uid = supabase.auth.currentUser!.id;
      final event = await ref.read(eventRepoProvider).createEvent({
        'organizer_id': uid, 'title': _title.text.trim(),
        'description': _desc.text.isEmpty ? null : _desc.text.trim(),
        'category': _category,
        'venue_name': _venue.text.isEmpty ? null : _venue.text.trim(),
        'address': _addr.text.isEmpty ? null : _addr.text.trim(),
        'city': _city.text.trim(),
        'starts_at': _startsAt!.toIso8601String(),
        'ends_at': _endsAt?.toIso8601String(),
        'registration_url': _regUrl.text.isEmpty ? null : _regUrl.text.trim(),
        'is_free': _isFree,
        'price_label': _isFree ? null : (_price.text.isEmpty ? null : _price.text.trim()),
        if (_lat != null) 'lat': _lat,
if (_lng != null) 'lng': _lng,
      });
      if (_image != null) {
        final bytes = await _image!.readAsBytes();
        final url = await ref.read(eventRepoProvider).uploadCoverBytes(event.id, bytes);
        await supabase.from('events').update({'cover_image_url': url}).eq('id', event.id);
      }
      if (mounted) {
  ref.invalidate(pendingPlacesProvider);
  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
    content: Text('✅ Event submitted! It will appear after admin approval.'),
    backgroundColor: AppTheme.primary));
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
    final dateFmt = DateFormat('EEE, MMM d – h:mm a');
    return Scaffold(
      appBar: AppBar(title: const Text('Post an Event')),
      body: Form(
        key: _formKey,
        child: ListView(padding: const EdgeInsets.all(20), children: [
          GestureDetector(
            onTap: _pickImage,
            child: Container(height: 160,
              decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(16),
                image: _image != null ? DecorationImage(image: NetworkImage(_image!.path), fit: BoxFit.cover) : null),
              child: _image == null ? const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
  Icon(Icons.add_photo_alternate, size: 48, color: Colors.grey),
  SizedBox(height: 8),
  Text('Add event cover photo', 
    style: TextStyle(color: Colors.grey),
    textAlign: TextAlign.center,
    overflow: TextOverflow.ellipsis),
]) : null),
          ),
          const SizedBox(height: 20),

          TextFormField(controller: _title, decoration: const InputDecoration(labelText: 'Event Title *'),
            validator: (v) => v!.isEmpty ? 'Required' : null),
          const SizedBox(height: 12),

          DropdownButtonFormField<String>(
            initialValue: _category,
            decoration: const InputDecoration(labelText: 'Category *'),
            items: AppConstants.eventCategories.where((c) => c['value'] != 'all').map((c) =>
              DropdownMenuItem(value: c['value'], child: Text('${c['emoji']} ${c['label']}'))).toList(),
            onChanged: (v) => setState(() => _category = v!),
          ),
          const SizedBox(height: 12),

          TextFormField(controller: _desc, maxLines: 4, decoration: const InputDecoration(labelText: 'Description')),
          const SizedBox(height: 12),

          // Date pickers
          ListTile(contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.calendar_today, color: AppTheme.primary),
            title: Text(_startsAt != null ? dateFmt.format(_startsAt!) : 'Start Date & Time *', style: TextStyle(color: _startsAt != null ? null : Colors.grey)),
            onTap: () => _pickDate(true)),
          ListTile(contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.calendar_today_outlined, color: Colors.grey),
            title: Text(_endsAt != null ? dateFmt.format(_endsAt!) : 'End Date & Time (optional)', style: const TextStyle(color: Colors.grey)),
            onTap: () => _pickDate(false)),

          const SizedBox(height: 12),
          TextFormField(controller: _venue, decoration: const InputDecoration(labelText: 'Venue Name', prefixIcon: Icon(Icons.location_city))),
          const SizedBox(height: 12),
          TextFormField(controller: _city, decoration: const InputDecoration(labelText: 'City *', prefixIcon: Icon(Icons.map_outlined)),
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

          // Free / Paid
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Free Event'),
            value: _isFree,
            activeThumbColor: AppTheme.primary,
            onChanged: (v) => setState(() => _isFree = v),
          ),
          if (!_isFree) ...[
            TextFormField(controller: _price, decoration: const InputDecoration(labelText: 'Price (e.g. 150 ETB)', prefixIcon: Icon(Icons.attach_money))),
            const SizedBox(height: 12),
          ],

          TextFormField(controller: _regUrl, keyboardType: TextInputType.url,
            decoration: const InputDecoration(labelText: 'Registration / Ticket Link', prefixIcon: Icon(Icons.link))),
          const SizedBox(height: 24),

          ElevatedButton(
            onPressed: _loading ? null : _submit,
            child: _loading ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                           : const Text('Submit Event'),
          ),
          const SizedBox(height: 12),
          Text('Your event will be reviewed before going live.', textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
        ]),
      ),
    );
  }
}

// Fix TimeOfDay -> TimeOfDay

