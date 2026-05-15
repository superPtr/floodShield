import 'package:flutter/material.dart';
import '../../services/location_service.dart';
import '../../services/ble_service.dart';
import 'send_or_open_sos_screen.dart';
import 'nearby_sos_screen.dart';

class RescueHomeScreen extends StatefulWidget {
  const RescueHomeScreen({super.key});

  @override
  State<RescueHomeScreen> createState() => _RescueHomeScreenState();
}

class _RescueHomeScreenState extends State<RescueHomeScreen> {
  final LocationService _locationService = LocationService();
  final BleService _bleService = BleService();

  Future<bool> _checkRequirements() async {
    final gpsEnabled = await _locationService.isLocationServiceEnabled();
    final bluetoothEnabled = await _bleService.isBluetoothEnabled();

    if (!gpsEnabled || !bluetoothEnabled) {
      if (!mounted) return false;

      String message;

      if (!gpsEnabled && !bluetoothEnabled) {
        message = 'Please enable GPS and Bluetooth to use the rescue module.';
      } else if (!gpsEnabled) {
        message = 'Please enable GPS to use the rescue module.';
      } else {
        message = 'Please enable Bluetooth to use the rescue module.';
      }

      await showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Requirements not met'),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );

      return false;
    }

    return true;
  }

  Future<void> _openSendOrOpenSos() async {
    final ready = await _checkRequirements();
    if (!ready || !mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const SendOrOpenSosScreen(),
      ),
    );
  }

  Future<void> _openActiveCases() async {
    final ready = await _checkRequirements();
    if (!ready || !mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const NearbySosScreen(),
      ),
    );
  }

  Widget _actionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required Color color,
  }) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: color.withOpacity(0.12),
                child: Icon(icon, color: color, size: 30),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: Colors.grey.shade700,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: Colors.grey.shade600),
            ],
          ),
        ),
      ),
    );
  }

  Widget _headerSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.health_and_safety, color: Colors.red.shade700, size: 28),
            const SizedBox(width: 10),
            const Text(
              'Rescue Module',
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

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _headerSection(),
          const SizedBox(height: 16),
          _actionCard(
            icon: Icons.sos,
            title: 'Send / Open SOS',
            subtitle: 'Request help and access your current SOS rescue session.',
            color: Colors.red,
            onTap: _openSendOrOpenSos,
          ),
          const SizedBox(height: 12),
          _actionCard(
            icon: Icons.volunteer_activism,
            title: 'View Active Rescue Cases',
            subtitle: 'Check active SOS cases and help nearby victims.',
            color: Colors.blue,
            onTap: _openActiveCases,
          ),
        ],
      ),
    );
  }
}