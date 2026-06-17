import 'package:flutter/material.dart';

/// Two side-by-side numeric inputs for manually entering a location's latitude
/// and longitude. The parent owns the controllers (so it can sync them with a
/// map picker), and is notified of parsed values via [onChanged]. Empty is
/// allowed (location is optional); out-of-range values fail form validation.
class LatLngFields extends StatelessWidget {
  final TextEditingController latController;
  final TextEditingController lngController;
  final void Function(double? lat, double? lng) onChanged;
  const LatLngFields({
    super.key,
    required this.latController,
    required this.lngController,
    required this.onChanged,
  });

  void _emit() {
    onChanged(
      double.tryParse(latController.text.trim()),
      double.tryParse(lngController.text.trim()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: TextFormField(
          controller: latController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          decoration: const InputDecoration(
            labelText: 'Latitude', hintText: 'e.g. 9.0107',
            prefixIcon: Icon(Icons.my_location)),
          onChanged: (_) => _emit(),
          validator: (v) {
            if (v == null || v.trim().isEmpty) return null;
            final d = double.tryParse(v.trim());
            if (d == null || d < -90 || d > 90) return 'Invalid';
            return null;
          },
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: TextFormField(
          controller: lngController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          decoration: const InputDecoration(
            labelText: 'Longitude', hintText: 'e.g. 38.7613'),
          onChanged: (_) => _emit(),
          validator: (v) {
            if (v == null || v.trim().isEmpty) return null;
            final d = double.tryParse(v.trim());
            if (d == null || d < -180 || d > 180) return 'Invalid';
            return null;
          },
        ),
      ),
    ]);
  }
}
