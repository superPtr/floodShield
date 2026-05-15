import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

import '../../services/location_service.dart';
import '../../services/rescue_service.dart';
import 'rescue_tracking_screen.dart';

class SendSosScreen extends StatefulWidget {
  const SendSosScreen({super.key});

  @override
  State<SendSosScreen> createState() => _SendSosScreenState();
}

class _SendSosScreenState extends State<SendSosScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _noteController = TextEditingController();
  final _peopleController = TextEditingController(text: '1');

  final _locationService = LocationService();
  final _rescueService = RescueService();

  Position? _position;
  String _locationName = 'Getting current location...';
  String _urgency = 'high';
  bool _loadingLocation = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();

    final user = FirebaseAuth.instance.currentUser;
    _nameController.text = user?.displayName ?? '';
    if (_nameController.text.trim().isEmpty) {
      _nameController.text = user?.email?.split('@').first ?? '';
    }

    _getLocation();
  }

  Future<void> _getLocation() async {
    setState(() {
      _loadingLocation = true;
      _locationName = 'Getting current location...';
    });

    try {
      final pos = await _locationService.getCurrentLocation();

      String name =
          'Lat ${pos.latitude.toStringAsFixed(5)}, Lng ${pos.longitude.toStringAsFixed(5)}';

      try {
        final places = await placemarkFromCoordinates(
          pos.latitude,
          pos.longitude,
        );

        if (places.isNotEmpty) {
          final p = places.first;
          final parts = [
            p.street,
            p.subLocality,
            p.locality,
            p.administrativeArea,
            p.country,
          ]
              .where((e) => e != null && e.trim().isNotEmpty)
              .cast<String>()
              .toList();

          if (parts.isNotEmpty) {
            name = parts.join(', ');
          }
        }
      } catch (_) {}

      if (!mounted) return;

      setState(() {
        _position = pos;
        _locationName = name;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _locationName = 'Unable to get location';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Location error: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _loadingLocation = false);
      }
    }
  }

  Future<void> _submitSos() async {
    if (!_formKey.currentState!.validate()) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _position == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please wait until location is available')),
      );
      return;
    }

    setState(() => _submitting = true);

    try {
      final sosId = await _rescueService.createSos(
        victimId: user.uid,
        victimName: _nameController.text.trim(),
        phoneNumber: _phoneController.text.trim(),
        locationName: _locationName,
        latitude: _position!.latitude,
        longitude: _position!.longitude,
        emergencyNote: _noteController.text.trim(),
        peopleCount: int.tryParse(_peopleController.text.trim()) ?? 1,
        urgencyLevel: _urgency,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('SOS sent successfully')),
      );

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => RescueTrackingScreen(sosId: sosId),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to send SOS: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _noteController.dispose();
    _peopleController.dispose();
    super.dispose();
  }

  Widget _headerSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.sos, color: Colors.red.shade700, size: 28),
            const SizedBox(width: 10),
            const Text(
              'Send SOS',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Divider(
          color: Colors.grey.shade400,
          thickness: 1,
        ),
      ],
    );
  }

  Widget _sectionCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Colors.red.shade700),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _urgencyChoice(String value, String label, Color color) {
    final selected = _urgency == value;

    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => _urgency = value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? color.withOpacity(0.14) : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? color : Colors.grey.shade300,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                color: selected ? color : Colors.grey,
                size: 20,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: selected ? color : Colors.grey.shade800,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canSubmit = !_submitting && !_loadingLocation && _position != null;

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              _headerSection(),
              const SizedBox(height: 14),
              _sectionCard(
                title: 'Location',
                icon: Icons.my_location,
                children: [
                  if (_loadingLocation)
                    const Row(
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 10),
                        Text('Getting location...'),
                      ],
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _locationName,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Latitude: ${_position?.latitude.toStringAsFixed(6) ?? '-'}',
                          style: TextStyle(color: Colors.grey.shade700),
                        ),
                        Text(
                          'Longitude: ${_position?.longitude.toStringAsFixed(6) ?? '-'}',
                          style: TextStyle(color: Colors.grey.shade700),
                        ),
                      ],
                    ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: _loadingLocation ? null : _getLocation,
                      child: const Text('Refresh Location'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _sectionCard(
                title: 'Victim Information',
                icon: Icons.person_outline,
                children: [
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Name',
                      prefixIcon: Icon(Icons.person),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter your name';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone Number',
                      prefixIcon: Icon(Icons.phone),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter your phone number';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _peopleController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Number of People',
                      prefixIcon: Icon(Icons.groups),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final number = int.tryParse(value?.trim() ?? '');
                      if (number == null || number <= 0) {
                        return 'Please enter a valid number';
                      }
                      return null;
                    },
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _sectionCard(
                title: 'Emergency Details',
                icon: Icons.emergency,
                children: [
                  Row(
                    children: [
                      _urgencyChoice('low', 'Low', Colors.green),
                      const SizedBox(width: 8),
                      _urgencyChoice('moderate', 'Moderate', Colors.orange),
                      const SizedBox(width: 8),
                      _urgencyChoice('high', 'High', Colors.red),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _noteController,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Emergency Note',
                      alignLabelWithHint: true,
                      prefixIcon: Icon(Icons.note_alt_outlined),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please describe your emergency situation';
                      }
                      return null;
                    },
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: canSubmit ? _submitSos : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red.shade700,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(_submitting ? 'Submitting...' : 'Send SOS Request'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}