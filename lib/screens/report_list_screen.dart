import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/flood_report_service.dart';
import 'report_map_screen.dart';

class ReportListScreen extends StatelessWidget {
  const ReportListScreen({super.key});

  String _formatTime(dynamic createdAt) {
    if (createdAt == null || createdAt is! Timestamp) {
      return 'No time';
    }

    final dateTime = createdAt.toDate();
    return '${dateTime.day}/${dateTime.month}/${dateTime.year} '
        '${dateTime.hour}:${dateTime.minute.toString().padLeft(2, '0')}';
  }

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

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    final reportService = FloodReportService();

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('flood_reports')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Something went wrong'));
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data!.docs;

          if (docs.isEmpty) {
            return const Center(child: Text('No flood reports yet'));
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Community Reports',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Divider(),
              const SizedBox(height: 8),
              ...docs.map((doc) {
                final data = doc.data() as Map<String, dynamic>;

                final locationName = data['locationName'] ?? 'Unknown location';
                final severity = data['severity'] ?? 'Unknown';
                final description = data['description'] ?? 'No description';
                final imageUrl = data['imageUrl'];

                final confirmCount = data['confirmCount'] ?? 0;
                final denyCount = data['denyCount'] ?? 0;

                final List<String> confirmedBy =
                    List<String>.from(data['confirmedBy'] ?? []);
                final List<String> deniedBy =
                    List<String>.from(data['deniedBy'] ?? []);

                final bool hasConfirmed =
                    currentUser != null && confirmedBy.contains(currentUser.uid);
                final bool hasDenied =
                    currentUser != null && deniedBy.contains(currentUser.uid);

                final createdAtText = _formatTime(data['createdAt']);
                final severityColor = _severityColor(severity);

                return Card(
                  margin: const EdgeInsets.only(bottom: 14),
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (imageUrl != null && imageUrl.toString().isNotEmpty)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.network(
                              imageUrl,
                              height: 180,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                        if (imageUrl != null && imageUrl.toString().isNotEmpty)
                          const SizedBox(height: 12),
                        Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: severityColor.withOpacity(0.12),
                              child: Icon(
                                Icons.flood,
                                color: severityColor,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                locationName,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Chip(
                              label: Text(
                                severity,
                                style: TextStyle(
                                  color: severityColor,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              backgroundColor:
                                  severityColor.withOpacity(0.12),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(description),
                        const SizedBox(height: 8),
                        Text('Reported at: $createdAtText'),
                        const SizedBox(height: 12),
                        const Divider(),
                        const SizedBox(height: 10),
                        if (data['latitude'] != null && data['longitude'] != null)
                          OutlinedButton.icon(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => ReportMapScreen(
                                    latitude:
                                        (data['latitude'] as num).toDouble(),
                                    longitude:
                                        (data['longitude'] as num).toDouble(),
                                    locationName: locationName,
                                    description: description,
                                    severity: severity,
                                    confirmCount: confirmCount,
                                    denyCount: denyCount,
                                    imageUrl: imageUrl,
                                    reportedAtText: createdAtText,
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.map),
                            label: const Text('View on Map'),
                          ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: currentUser == null
                                    ? null
                                    : () async {
                                        await reportService.voteConfirm(
                                          reportId: doc.id,
                                          userId: currentUser.uid,
                                        );
                                      },
                                icon: Icon(
                                  Icons.check_circle,
                                  color: hasConfirmed ? Colors.green : null,
                                ),
                                label: Text('Confirm ($confirmCount)'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: currentUser == null
                                    ? null
                                    : () async {
                                        await reportService.voteDeny(
                                          reportId: doc.id,
                                          userId: currentUser.uid,
                                        );
                                      },
                                icon: Icon(
                                  Icons.cancel,
                                  color: hasDenied ? Colors.red : null,
                                ),
                                label: Text('Deny ($denyCount)'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}