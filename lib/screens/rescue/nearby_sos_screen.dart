import 'package:flutter/material.dart';
import '../../models/sos_request.dart';
import '../../services/rescue_service.dart';
import 'rescue_tracking_screen.dart';

class NearbySosScreen extends StatefulWidget {
  const NearbySosScreen({super.key});

  @override
  State<NearbySosScreen> createState() => _NearbySosScreenState();
}

class _NearbySosScreenState extends State<NearbySosScreen> {
  final RescueService rescueService = RescueService();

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
        return 'Waiting victim confirmation';
      default:
        return status;
    }
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_outline, size: 70, color: Colors.green.shade400),
            const SizedBox(height: 16),
            const Text(
              'No active rescue cases',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Active SOS requests will appear here when users need rescue assistance.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade700),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sosCard(SosRequest sos) {
    final urgencyColor = _urgencyColor(sos.urgencyLevel);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => RescueTrackingScreen(sosId: sos.id),
            ),
          );

          if (!mounted) return;
          setState(() {});
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: urgencyColor.withOpacity(0.15),
                    child: Icon(Icons.sos, color: urgencyColor),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      sos.victimName,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: urgencyColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      sos.urgencyLevel.toUpperCase(),
                      style: TextStyle(
                        color: urgencyColor,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(Icons.people_alt_outlined, size: 18, color: Colors.grey.shade700),
                  const SizedBox(width: 6),
                  Text('${sos.peopleCount} people'),
                  const SizedBox(width: 16),
                  Icon(Icons.timeline, size: 18, color: Colors.grey.shade700),
                  const SizedBox(width: 6),
                  Expanded(child: Text(_statusLabel(sos.status))),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(Icons.location_on_outlined, size: 18, color: Colors.grey.shade700),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      sos.locationName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              if (sos.emergencyNote.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  sos.emergencyNote,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.grey.shade800),
                ),
              ],
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'Tap to view tracking',
                  style: TextStyle(
                    color: Colors.blue.shade700,
                    fontWeight: FontWeight.w600,
                  ),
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
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(title: const Text('Active Rescue Cases')),
      body: StreamBuilder<List<SosRequest>>(
        stream: rescueService.getActiveSos(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final sosList = snapshot.data ?? [];

          if (sosList.isEmpty) {
            return _emptyState();
          }

          return ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 10),
            itemCount: sosList.length,
            itemBuilder: (context, index) {
              return _sosCard(sosList[index]);
            },
          );
        },
      ),
    );
  }
}