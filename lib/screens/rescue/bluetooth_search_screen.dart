import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../../services/ble_service.dart';

class BluetoothSearchScreen extends StatefulWidget {
  const BluetoothSearchScreen({super.key});

  @override
  State<BluetoothSearchScreen> createState() => _BluetoothSearchScreenState();
}

class _BluetoothSearchScreenState extends State<BluetoothSearchScreen> {
  final BleService _bleService = BleService();

  bool _isScanning = false;
  int? _rssi;
  String _closeness = 'Unknown';
  String _status = 'Not scanning';

  @override
  void dispose() {
    _bleService.stopVictimScan();
    _bleService.dispose();
    super.dispose();
  }

  Future<void> _startScan() async {
    setState(() {
      _isScanning = true;
      _status = 'Scanning for victim...';
      _rssi = null;
      _closeness = 'Unknown';
    });

    try {
      await _bleService.startVictimScan(
        onResults: (results) {
          if (!mounted) return;
          if (results.isEmpty) return;

          ScanResult? target;

          for (final r in results) {
            if (target == null || r.rssi > target.rssi) {
              target = r;
            }
          }

          if (target == null) return;

          setState(() {
            _rssi = target!.rssi;
            _closeness = _bleService.rssiToCloseness(target!.rssi);
            _status = 'Victim beacon detected';
          });
        },
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _status = 'Scan failed: $e';
        _isScanning = false;
      });
    }
  }

  Future<void> _stopScan() async {
    await _bleService.stopVictimScan();

    if (!mounted) return;

    setState(() {
      _isScanning = false;
      _status = 'Scan stopped';
    });
  }

  Color _statusColor() {
    if (_status.contains('failed')) return Colors.red;
    if (_status.contains('detected')) return Colors.green;
    if (_status.contains('Scanning')) return Colors.blue;
    return Colors.grey;
  }

  Color _closenessColor() {
    switch (_closeness.toLowerCase()) {
      case 'strong':
        return Colors.green;
      case 'medium':
        return Colors.orange;
      case 'weak':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  double _signalProgress() {
    if (_rssi == null) return 0.0;
    final value = ((_rssi! + 100) / 60).clamp(0.0, 1.0);
    return value;
  }

  Widget _headerSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.bluetooth_searching,
                color: Colors.blue.shade700, size: 28),
            const SizedBox(width: 10),
            const Text(
              'Nearby Bluetooth Search',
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

  Widget _infoCard({
    required IconData icon,
    required String title,
    required Widget child,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Colors.blue.shade700),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor();
    final closenessColor = _closenessColor();

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _headerSection(),
            const SizedBox(height: 14),
            _infoCard(
              icon: Icons.radar,
              title: 'Scan Status',
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: statusColor.withOpacity(0.12),
                    child: Icon(Icons.bluetooth, color: statusColor),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _status,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _infoCard(
              icon: Icons.network_cell,
              title: 'Signal Information',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Signal Strength (RSSI)',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        _rssi != null ? '${_rssi!} dBm' : 'Unknown',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: _rssi != null ? Colors.black87 : Colors.grey,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: _signalProgress(),
                      minHeight: 10,
                      backgroundColor: Colors.grey.shade300,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Closeness',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: closenessColor.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _closeness,
                          style: TextStyle(
                            color: closenessColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isScanning ? null : _startScan,
                style: ElevatedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text('Start Scan'),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton(
                onPressed: _isScanning ? _stopScan : null,
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text('Stop Scan'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}