import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../services/location_service.dart';

class LocationGateScreen extends StatefulWidget {
  final Widget child;

  const LocationGateScreen({
    super.key,
    required this.child,
  });

  @override
  State<LocationGateScreen> createState() => _LocationGateScreenState();
}

class _LocationGateScreenState extends State<LocationGateScreen> {
  final LocationService locationService = LocationService();

  bool isLoading = true;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    _prepareLocation();
  }

  Future<void> _prepareLocation() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final Position position = await locationService.getCurrentLocation();

      await locationService.saveCurrentUserLocation(
        position: position,
      );

      if (!mounted) return;

      setState(() {
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        errorMessage = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (errorMessage != null) {
      return Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.location_off,
                  size: 80,
                  color: Colors.red,
                ),
                const SizedBox(height: 20),
                const Text(
                  'GPS Required',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'FloodShield needs your location to show nearby flood risks and alerts.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  errorMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.red),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: _prepareLocation,
                  icon: const Icon(Icons.my_location),
                  label: const Text('Enable GPS / Try Again'),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () {
                    Geolocator.openLocationSettings();
                  },
                  child: const Text('Open Location Settings'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return widget.child;
  }
}