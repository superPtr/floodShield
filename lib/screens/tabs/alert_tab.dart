import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../report_map_screen.dart';

class AlertTab extends StatelessWidget {
  const AlertTab({super.key});

  List<String> get _activeStatuses => const [
        'pending',
        'responding',
        'reached',
        'resolution_requested',
      ];

  Color _severityColor(String severity) {
    switch (severity.toLowerCase()) {
      case 'low':
        return Colors.green;
      case 'moderate':
        return Colors.orange;
      case 'high':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  double _riskRadiusKm(String severity) {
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

  bool _isRecentFloodReport(Map<String, dynamic> data) {
    final createdAt = data['createdAt'];

    if (createdAt == null || createdAt is! Timestamp) {
      return false;
    }

    final reportTime = createdAt.toDate();
    return DateTime.now().difference(reportTime).inHours <= 24;
  }

  bool _isAcceptedByCommunity(Map<String, dynamic> data) {
    final confirmCount = data['confirmCount'] ?? 0;
    final denyCount = data['denyCount'] ?? 0;

    return denyCount <= confirmCount;
  }

  double _distanceKm({
    required double userLat,
    required double userLng,
    required double eventLat,
    required double eventLng,
  }) {
    final meters = Geolocator.distanceBetween(
      userLat,
      userLng,
      eventLat,
      eventLng,
    );

    return meters / 1000;
  }

  String _formatTime(dynamic createdAt) {
    if (createdAt == null || createdAt is! Timestamp) {
      return 'Unknown time';
    }

    final dateTime = createdAt.toDate();

    return '${dateTime.day}/${dateTime.month}/${dateTime.year} '
        '${dateTime.hour}:${dateTime.minute.toString().padLeft(2, '0')}';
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
        return 'Waiting for confirmation';
      default:
        return status;
    }
  }

  Future<void> _markFloodAsRead({
    required String userId,
    required String floodId,
  }) async {
    await FirebaseFirestore.instance.collection('alert_reads').doc(userId).set({
      'readFloodIds': FieldValue.arrayUnion([floodId]),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> _markSosAsRead({
    required String userId,
    required String sosId,
  }) async {
    await FirebaseFirestore.instance.collection('alert_reads').doc(userId).set({
      'readSosIds': FieldValue.arrayUnion([sosId]),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Divider(height: 1),
        ],
      ),
    );
  }

  Widget _readStatusChip({
    required bool isRead,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: isRead
            ? Colors.grey.withOpacity(0.14)
            : Colors.red.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        isRead ? 'READ' : 'UNREAD',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: isRead ? Colors.grey.shade700 : Colors.red.shade700,
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.notifications_none,
              size: 72,
              color: Colors.grey.shade500,
            ),
            const SizedBox(height: 16),
            const Text(
              'No active alerts',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Nearby flood alerts and SOS rescue alerts will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade700),
            ),
          ],
        ),
      ),
    );
  }

  Widget _floodAlertCard({
    required BuildContext context,
    required String userId,
    required String floodId,
    required bool isRead,
    required String locationName,
    required String description,
    required String severity,
    required int confirmCount,
    required int denyCount,
    required double latitude,
    required double longitude,
    required String createdAtText,
  }) {
    final color = _severityColor(severity);

    return Opacity(
      opacity: isRead ? 0.58 : 1.0,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        elevation: isRead ? 1 : 4,
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: isRead ? Colors.transparent : color.withOpacity(0.55),
            width: isRead ? 0 : 1.3,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () async {
            await _markFloodAsRead(
              userId: userId,
              floodId: floodId,
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!isRead)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'NEW FLOOD ALERT',
                      style: TextStyle(
                        color: Colors.red.shade700,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: color.withOpacity(0.14),
                      child: Icon(
                        Icons.flood_rounded,
                        color: color,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '$severity Flood Nearby',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    _readStatusChip(isRead: isRead),
                  ],
                ),

                const SizedBox(height: 12),

                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.location_on_rounded,
                      size: 18,
                      color: Colors.grey.shade700,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        locationName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                Row(
                  children: [
                    Icon(
                      Icons.access_time_rounded,
                      size: 18,
                      color: Colors.grey.shade700,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(createdAtText),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                Row(
                  children: [
                    Icon(
                      Icons.verified_rounded,
                      size: 18,
                      color: Colors.grey.shade700,
                    ),
                    const SizedBox(width: 6),
                    Text('Confirm: $confirmCount | Deny: $denyCount'),
                  ],
                ),

                const SizedBox(height: 8),

                Text(
                  description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.grey.shade800,
                  ),
                ),

                const SizedBox(height: 14),

                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await _markFloodAsRead(
                        userId: userId,
                        floodId: floodId,
                      );

                      if (!context.mounted) return;

                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ReportMapScreen(
                            latitude: latitude,
                            longitude: longitude,
                            locationName: locationName,
                            description: description,
                            severity: severity,
                            confirmCount: confirmCount,
                            denyCount: denyCount,
                            reportedAtText: createdAtText,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.map_rounded),
                    label: const Text('View on Map'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sosAlertCard({
    required String userId,
    required String sosId,
    required bool isRead,
    required String name,
    required String phone,
    required String location,
    required String urgency,
    required String status,
    required int peopleCount,
    required String note,
  }) {
    final color = _severityColor(urgency);

    return Opacity(
      opacity: isRead ? 0.58 : 1.0,
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        elevation: isRead ? 1 : 4,
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: isRead ? Colors.transparent : color.withOpacity(0.55),
            width: isRead ? 0 : 1.3,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () async {
            await _markSosAsRead(
              userId: userId,
              sosId: sosId,
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!isRead)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'NEW SOS ALERT',
                      style: TextStyle(
                        color: Colors.red.shade700,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: color.withOpacity(0.14),
                      child: Icon(
                        Icons.sos_rounded,
                        color: color,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'SOS from $name',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    _readStatusChip(isRead: isRead),
                  ],
                ),

                const SizedBox(height: 12),

                Row(
                  children: [
                    Icon(
                      Icons.timeline_rounded,
                      size: 18,
                      color: Colors.grey.shade700,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(_statusLabel(status)),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                Row(
                  children: [
                    Icon(
                      Icons.priority_high_rounded,
                      size: 18,
                      color: Colors.grey.shade700,
                    ),
                    const SizedBox(width: 6),
                    Text('Urgency: ${urgency.toUpperCase()}'),
                  ],
                ),

                const SizedBox(height: 8),

                Row(
                  children: [
                    Icon(
                      Icons.people_rounded,
                      size: 18,
                      color: Colors.grey.shade700,
                    ),
                    const SizedBox(width: 6),
                    Text('$peopleCount people'),
                  ],
                ),

                const SizedBox(height: 8),

                Row(
                  children: [
                    Icon(
                      Icons.phone_rounded,
                      size: 18,
                      color: Colors.grey.shade700,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(phone.isEmpty ? '-' : phone),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.location_on_rounded,
                      size: 18,
                      color: Colors.grey.shade700,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        location,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),

                if (note.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    note,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.grey.shade800,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Center(
        child: Text('Please login to view alerts'),
      );
    }

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .snapshots(),
        builder: (context, userSnapshot) {
          final userData =
              userSnapshot.data?.data() as Map<String, dynamic>?;

          final userLat = userData?['currentLatitude'];
          final userLng = userData?['currentLongitude'];

          return StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance
                .collection('alert_reads')
                .doc(user.uid)
                .snapshots(),
            builder: (context, readSnapshot) {
              final readData =
                  readSnapshot.data?.data() as Map<String, dynamic>?;

              final readFloodIds = List<String>.from(
                readData?['readFloodIds'] ?? [],
              );

              final readSosIds = List<String>.from(
                readData?['readSosIds'] ?? [],
              );

              return StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('flood_reports')
                    .orderBy('createdAt', descending: true)
                    .snapshots(),
                builder: (context, floodSnapshot) {
                  final floodDocs = floodSnapshot.data?.docs ?? [];

                  final nearbyFloodDocs = floodDocs.where((doc) {
                    final data = doc.data() as Map<String, dynamic>;

                    final latitude = data['latitude'];
                    final longitude = data['longitude'];
                    final severity = data['severity'] ?? 'Unknown';

                    if (userLat == null || userLng == null) {
                      return false;
                    }

                    if (latitude == null || longitude == null) {
                      return false;
                    }

                    if (!_isRecentFloodReport(data)) {
                      return false;
                    }

                    if (!_isAcceptedByCommunity(data)) {
                      return false;
                    }

                    final distance = _distanceKm(
                      userLat: (userLat as num).toDouble(),
                      userLng: (userLng as num).toDouble(),
                      eventLat: (latitude as num).toDouble(),
                      eventLng: (longitude as num).toDouble(),
                    );

                    return distance <= _riskRadiusKm(severity);
                  }).toList();

                  return StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('sos_requests')
                        .where('status', whereIn: _activeStatuses)
                        .orderBy('createdAt', descending: true)
                        .snapshots(),
                    builder: (context, sosSnapshot) {
                      if (sosSnapshot.hasError) {
                        return Center(
                          child: Text(
                            'Failed to load alerts: ${sosSnapshot.error}',
                          ),
                        );
                      }

                      if (sosSnapshot.connectionState ==
                              ConnectionState.waiting &&
                          floodSnapshot.connectionState ==
                              ConnectionState.waiting) {
                        return const Center(
                          child: CircularProgressIndicator(),
                        );
                      }

                      final sosDocs = sosSnapshot.data?.docs ?? [];

                      if (nearbyFloodDocs.isEmpty && sosDocs.isEmpty) {
                        return _emptyState();
                      }

                      return ListView(
                        padding: const EdgeInsets.only(bottom: 24),
                        children: [
                          if (nearbyFloodDocs.isNotEmpty)
                            _sectionHeader('Nearby Flood Alerts'),

                          ...nearbyFloodDocs.map((doc) {
                            final data = doc.data() as Map<String, dynamic>;

                            return _floodAlertCard(
                              context: context,
                              userId: user.uid,
                              floodId: doc.id,
                              isRead: readFloodIds.contains(doc.id),
                              locationName:
                                  data['locationName'] ?? 'Unknown location',
                              description:
                                  data['description'] ?? 'No description',
                              severity: data['severity'] ?? 'Unknown',
                              confirmCount: data['confirmCount'] ?? 0,
                              denyCount: data['denyCount'] ?? 0,
                              latitude:
                                  (data['latitude'] as num).toDouble(),
                              longitude:
                                  (data['longitude'] as num).toDouble(),
                              createdAtText: _formatTime(data['createdAt']),
                            );
                          }),

                          if (sosDocs.isNotEmpty)
                            _sectionHeader('SOS Rescue Alerts'),

                          ...sosDocs.map((doc) {
                            final data = doc.data() as Map<String, dynamic>;

                            return _sosAlertCard(
                              userId: user.uid,
                              sosId: doc.id,
                              isRead: readSosIds.contains(doc.id),
                              name: data['victimName'] ?? 'Unknown',
                              phone: data['phoneNumber'] ?? '',
                              location:
                                  data['locationName'] ?? 'Unknown location',
                              urgency: data['urgencyLevel'] ?? 'high',
                              status: data['status'] ?? 'pending',
                              peopleCount: data['peopleCount'] ?? 1,
                              note: data['emergencyNote'] ?? '',
                            );
                          }),
                        ],
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}