import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class ReportMapScreen extends StatelessWidget {
  final double latitude;
  final double longitude;
  final String locationName;
  final String description;
  final String severity;
  final int confirmCount;
  final int denyCount;
  final String? imageUrl;
  final String? reportedAtText;

  const ReportMapScreen({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.locationName,
    required this.description,
    required this.severity,
    required this.confirmCount,
    required this.denyCount,
    this.imageUrl,
    this.reportedAtText,
  });

  Color _severityColor(String severity) {
    switch (severity.toLowerCase()) {
      case 'high':
        return Colors.red;
      case 'moderate':
        return Colors.orange;
      case 'low':
        return Colors.green;
      default:
        return Colors.blueGrey;
    }
  }

  double _severityRadiusKm(String severity) {
    switch (severity.toLowerCase()) {
      case 'high':
        return 5.0;
      case 'moderate':
        return 3.0;
      case 'low':
        return 1.0;
      default:
        return 2.0;
    }
  }

  BitmapDescriptor _markerIcon(String severity) {
    switch (severity.toLowerCase()) {
      case 'high':
        return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed);
      case 'moderate':
        return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange);
      case 'low':
        return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen);
      default:
        return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueViolet);
    }
  }

  @override
  Widget build(BuildContext context) {
    final position = LatLng(latitude, longitude);
    final color = _severityColor(severity);
    final radiusKm = _severityRadiusKm(severity);

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text('Flood Event'),
      ),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: position,
              zoom: 14,
            ),
            markers: {
              Marker(
                markerId: const MarkerId('selected_report'),
                position: position,
                icon: _markerIcon(severity),
                infoWindow: InfoWindow(
                  title: locationName,
                  snippet: '$severity flood event',
                ),
              ),
            },
            circles: {
              Circle(
                circleId: const CircleId('flood_scope'),
                center: position,
                radius: radiusKm * 1000,
                strokeColor: color,
                strokeWidth: 2,
                fillColor: color.withOpacity(0.16),
              ),
            },
            myLocationEnabled: true,
            myLocationButtonEnabled: true,
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: Card(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              elevation: 5,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (imageUrl != null && imageUrl!.isNotEmpty)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.network(
                            imageUrl!,
                            height: 150,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        ),
                      if (imageUrl != null && imageUrl!.isNotEmpty)
                        const SizedBox(height: 12),
                      Row(
                        children: [
                          Icon(Icons.flood, color: color),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '$severity Flood Event',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: color,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const Divider(height: 1),
                      const SizedBox(height: 10),
                      Text(
                        locationName,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      Text(description),
                      if (reportedAtText != null) ...[
                        const SizedBox(height: 8),
                        Text('Reported at: $reportedAtText'),
                      ],
                      const SizedBox(height: 8),
                      Text('Confirm: $confirmCount | Deny: $denyCount'),
                      const SizedBox(height: 8),
                      Text('Risk radius: ${radiusKm.toStringAsFixed(0)} km'),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}