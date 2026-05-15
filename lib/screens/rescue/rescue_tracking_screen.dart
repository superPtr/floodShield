import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../models/sos_request.dart';
import '../../services/location_service.dart';
import '../../services/rescue_service.dart';
import '../../services/ble_service.dart';
import 'bluetooth_search_screen.dart';

class RescueTrackingScreen extends StatefulWidget {
  final String sosId;

  const RescueTrackingScreen({super.key, required this.sosId});

  @override
  State<RescueTrackingScreen> createState() => _RescueTrackingScreenState();
}

class _RescueTrackingScreenState extends State<RescueTrackingScreen> {
  final RescueService _rescueService = RescueService();
  final LocationService _locationService = LocationService();
  final BleService _bleService = BleService();

  GoogleMapController? _mapController;
  Timer? _victimLocationTimer;
  Timer? _deviceLocationTimer;

  String? _currentVictimId;
  LatLng? _currentDeviceLatLng;
  String? _lastShownStatus;
  bool _beaconEnabled = false;

  @override
  void initState() {
    super.initState();
    _startCurrentDeviceLocationUpdates();
  }

  void _startVictimLocationUpdates(String sosId, String victimId) {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;
    if (currentUser.uid != victimId) return;
    if (_victimLocationTimer != null) return;

    _victimLocationTimer = Timer.periodic(const Duration(seconds: 8), (_) async {
      try {
        final position = await _locationService.getCurrentLocation();

        await _rescueService.updateVictimLocation(
          sosId: sosId,
          latitude: position.latitude,
          longitude: position.longitude,
        );
      } catch (e) {
        debugPrint('Victim location update failed: $e');
      }
    });
  }

  void _stopVictimLocationUpdates() {
    _victimLocationTimer?.cancel();
    _victimLocationTimer = null;
  }

  Future<void> _updateCurrentDeviceLocationOnce() async {
    try {
      final position = await _locationService.getCurrentLocation();

      if (!mounted) return;

      setState(() {
        _currentDeviceLatLng = LatLng(position.latitude, position.longitude);
      });
    } catch (e) {
      debugPrint('Failed to get current device location: $e');
    }
  }

  void _startCurrentDeviceLocationUpdates() {
    if (_deviceLocationTimer != null) return;

    _updateCurrentDeviceLocationOnce();

    _deviceLocationTimer =
        Timer.periodic(const Duration(seconds: 8), (_) async {
      await _updateCurrentDeviceLocationOnce();
    });
  }

  void _stopCurrentDeviceLocationUpdates() {
    _deviceLocationTimer?.cancel();
    _deviceLocationTimer = null;
  }

  double? _calculateDistanceInMeters({
    required double victimLat,
    required double victimLng,
  }) {
    if (_currentDeviceLatLng == null) return null;

    return Geolocator.distanceBetween(
      _currentDeviceLatLng!.latitude,
      _currentDeviceLatLng!.longitude,
      victimLat,
      victimLng,
    );
  }

  Future<void> _acceptSos(String sosId) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    await _rescueService.acceptSos(
      sosId: sosId,
      rescuerId: user.uid,
      rescuerName: user.email ?? 'Rescuer',
    );
  }

  Future<void> _markReached(String sosId) async {
    await _rescueService.updateSosStatus(
      sosId: sosId,
      status: 'reached',
    );
  }

  Future<void> _requestResolve(String sosId) async {
    await _rescueService.updateSosStatus(
      sosId: sosId,
      status: 'resolution_requested',
    );
  }

  Future<void> _confirmResolved(String sosId) async {
    await _bleService.stopDistressBeacon();

    await _rescueService.updateSosStatus(
      sosId: sosId,
      status: 'resolved',
    );
  }

  Future<void> _enableNearbyBeacon() async {
    try {
      await _bleService.startDistressBeacon();

      if (!mounted) return;

      setState(() {
        _beaconEnabled = true;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nearby beacon enabled')),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to start beacon: $e')),
      );
    }
  }

  Future<void> _cancelSos(String sosId) async {
    await _bleService.stopDistressBeacon();
    await _rescueService.cancelSos(sosId);

    if (!mounted) return;
    Navigator.pop(context);
  }

  @override
  void dispose() {
    _stopVictimLocationUpdates();
    _stopCurrentDeviceLocationUpdates();
    _mapController?.dispose();
    super.dispose();
  }

  Color _urgencyColor(String urgency) {
    switch (urgency.toLowerCase()) {
      case 'low':
        return Colors.green;
      case 'moderate':
      case 'medium':
        return Colors.orange;
      case 'high':
      case 'critical':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'pending':
        return 'Waiting for rescuer';
      case 'responding':
        return 'Rescuer on the way';
      case 'reached':
        return 'Rescuer reached';
      case 'resolution_requested':
        return 'Waiting for victim confirmation';
      case 'resolved':
        return 'Resolved';
      case 'cancelled':
        return 'Cancelled';
      default:
        return status;
    }
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: Colors.grey.shade700),
          const SizedBox(width: 8),
          SizedBox(
            width: 105,
            child: Text(
              label,
              style: TextStyle(color: Colors.grey.shade700),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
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
        padding: const EdgeInsets.all(15),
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
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _victimPanel(SosRequest sos) {
    final urgentColor = _urgencyColor(sos.urgencyLevel);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionCard(
          title: 'SOS Status',
          icon: Icons.notifications_active_outlined,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _statusLabel(sos.status),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Chip(
                  label: Text(
                    sos.urgencyLevel.toUpperCase(),
                    style: TextStyle(color: urgentColor, fontWeight: FontWeight.bold),
                  ),
                  backgroundColor: urgentColor.withOpacity(0.12),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              sos.status == 'pending'
                  ? 'Your SOS has been sent. Please keep this screen open.'
                  : sos.status == 'responding'
                      ? 'A rescuer has accepted your request and is on the way.'
                      : sos.status == 'reached'
                          ? 'The rescuer has reached your location.'
                          : sos.status == 'resolution_requested'
                              ? 'The rescuer marked the case as completed. Please confirm if you are safe.'
                              : 'SOS update received.',
              style: TextStyle(color: Colors.grey.shade800, height: 1.3),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _sectionCard(
          title: 'Your Submitted Details',
          icon: Icons.assignment_outlined,
          children: [
            _infoRow(Icons.person, 'Name', sos.victimName),
            _infoRow(Icons.phone, 'Phone', sos.phoneNumber.isEmpty ? '-' : sos.phoneNumber),
            _infoRow(Icons.people, 'People', '${sos.peopleCount}'),
            _infoRow(Icons.location_on, 'Location', sos.locationName),
            if (sos.emergencyNote.isNotEmpty)
              _infoRow(Icons.note_alt, 'Note', sos.emergencyNote),
          ],
        ),
        const SizedBox(height: 12),
        if (sos.status == 'resolution_requested')
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('Confirm Rescue Completed?'),
                    content: const Text(
                      'Only confirm if you are safe and the rescue case can be ended.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Not Yet'),
                      ),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Confirm'),
                      ),
                    ],
                  ),
                );

                if (confirm == true) {
                  await _confirmResolved(sos.id);
                }
              },
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Confirm Rescue Completed'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade700,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        if (sos.status == 'pending' ||
            sos.status == 'responding' ||
            sos.status == 'reached') ...[
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _beaconEnabled ? null : _enableNearbyBeacon,
              icon: const Icon(Icons.bluetooth_searching),
              label: Text(_beaconEnabled ? 'Nearby Beacon Enabled' : 'Enable Nearby Beacon'),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('Cancel SOS?'),
                    content: const Text('Are you sure you want to stop the SOS request?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('No'),
                      ),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Yes'),
                      ),
                    ],
                  ),
                );

                if (confirm == true) {
                  await _cancelSos(sos.id);
                }
              },
              icon: const Icon(Icons.cancel_outlined),
              label: const Text('Cancel SOS'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _rescuerPanel({
    required SosRequest sos,
    required bool isAssignedRescuer,
    required double? distanceMeters,
    required bool canStartNearbySearch,
  }) {
    final urgentColor = _urgencyColor(sos.urgencyLevel);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionCard(
          title: 'Victim Details',
          icon: Icons.person_pin_circle_outlined,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    sos.victimName,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Chip(
                  label: Text(
                    sos.urgencyLevel.toUpperCase(),
                    style: TextStyle(color: urgentColor, fontWeight: FontWeight.bold),
                  ),
                  backgroundColor: urgentColor.withOpacity(0.12),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _infoRow(Icons.timeline, 'Status', _statusLabel(sos.status)),
            _infoRow(Icons.phone, 'Phone', sos.phoneNumber.isEmpty ? '-' : sos.phoneNumber),
            _infoRow(Icons.people, 'People', '${sos.peopleCount}'),
            _infoRow(Icons.location_on, 'Location', sos.locationName),
            if (distanceMeters != null)
              _infoRow(
                Icons.social_distance,
                'Distance',
                '${distanceMeters.toStringAsFixed(1)} m',
              ),
            if (sos.emergencyNote.isNotEmpty)
              _infoRow(Icons.note_alt, 'Note', sos.emergencyNote),
          ],
        ),
        const SizedBox(height: 12),
        if (isAssignedRescuer)
          _sectionCard(
            title: 'Nearby Search',
            icon: Icons.bluetooth_searching,
            children: [
              Text(
                canStartNearbySearch
                    ? 'You are close enough. Use Bluetooth to find the victim more precisely.'
                    : 'Move closer to the victim using GPS. Bluetooth search will be enabled within 30 meters.',
                style: TextStyle(color: Colors.grey.shade800, height: 1.3),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: canStartNearbySearch
                      ? () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const BluetoothSearchScreen(),
                            ),
                          );
                        }
                      : null,
                  icon: const Icon(Icons.bluetooth),
                  label: const Text('Start Nearby Bluetooth Search'),
                ),
              ),
            ],
          ),
        const SizedBox(height: 12),
        _sectionCard(
          title: 'Rescue Actions',
          icon: Icons.health_and_safety_outlined,
          children: [
            if (sos.status == 'pending')
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    await _acceptSos(sos.id);
                  },
                  icon: const Icon(Icons.volunteer_activism),
                  label: const Text('Accept Rescue'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue.shade700,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
            if (sos.status == 'responding' && isAssignedRescuer)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    await _markReached(sos.id);
                  },
                  icon: const Icon(Icons.place),
                  label: const Text('Mark Reached'),
                ),
              ),
            if (sos.status == 'reached' && isAssignedRescuer)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: const Text('Request Completion?'),
                        content: const Text(
                          'This will ask the victim to confirm that the rescue is completed.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Cancel'),
                          ),
                          ElevatedButton(
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('Request'),
                          ),
                        ],
                      ),
                    );

                    if (confirm == true) {
                      await _requestResolve(sos.id);
                    }
                  },
                  icon: const Icon(Icons.done_all),
                  label: const Text('Request Rescue Completion'),
                ),
              ),
            if (sos.status == 'resolution_requested' && isAssignedRescuer)
              const Text(
                'Waiting for the victim to confirm that the rescue is completed.',
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(title: const Text('Rescue Tracking')),
      body: StreamBuilder<SosRequest>(
        stream: _rescueService.getSosById(widget.sosId),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final sos = snapshot.data!;

          final currentUser = FirebaseAuth.instance.currentUser;
          final isVictim = currentUser?.uid == sos.victimId;
          final isAssignedRescuer = currentUser?.uid == sos.assignedRescuerId;

          if (_lastShownStatus != sos.status) {
            _lastShownStatus = sos.status;

            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;

              if (isVictim && sos.status == 'reached') {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Rescuer has reached your location')),
                );
              }

              if (isVictim && sos.status == 'resolution_requested') {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Please confirm whether the rescue is completed'),
                  ),
                );
              }

              if (sos.status == 'resolved') {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Rescue completed')),
                );
                Navigator.pop(context);
              }
            });
          }

          if (_currentVictimId != sos.victimId) {
            _currentVictimId = sos.victimId;
            _startVictimLocationUpdates(widget.sosId, sos.victimId);
          }

          final victimPosition = LatLng(sos.latitude, sos.longitude);

          final distanceMeters = _calculateDistanceInMeters(
            victimLat: sos.latitude,
            victimLng: sos.longitude,
          );

          final canStartNearbySearch =
              !isVictim &&
              isAssignedRescuer &&
              distanceMeters != null &&
              distanceMeters <= 30;

          final markers = <Marker>{
            Marker(
              markerId: const MarkerId('victim'),
              position: victimPosition,
              infoWindow: InfoWindow(
                title: isVictim ? 'You' : sos.victimName,
                snippet: _statusLabel(sos.status),
              ),
            ),
          };

          if (_currentDeviceLatLng != null) {
            markers.add(
              Marker(
                markerId: const MarkerId('currentDevice'),
                position: _currentDeviceLatLng!,
                infoWindow: InfoWindow(
                  title: isVictim ? 'You' : 'Rescuer',
                ),
                icon: BitmapDescriptor.defaultMarkerWithHue(
                  BitmapDescriptor.hueBlue,
                ),
              ),
            );
          }

          return Column(
            children: [
              Expanded(
                child: GoogleMap(
                  initialCameraPosition: CameraPosition(
                    target: victimPosition,
                    zoom: 16,
                  ),
                  markers: markers,
                  myLocationEnabled: true,
                  myLocationButtonEnabled: true,
                  onMapCreated: (controller) {
                    _mapController = controller;
                  },
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: isVictim
                      ? _victimPanel(sos)
                      : _rescuerPanel(
                          sos: sos,
                          isAssignedRescuer: isAssignedRescuer,
                          distanceMeters: distanceMeters,
                          canStartNearbySearch: canStartNearbySearch,
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}