import 'package:cloud_firestore/cloud_firestore.dart';

class SosRequest {
  final String id;
  final String victimId;
  final String victimName;
  final String phoneNumber;
  final String locationName;
  final double latitude;
  final double longitude;
  final String emergencyNote;
  final int peopleCount;
  final String urgencyLevel;
  final String status;
  final String? assignedRescuerId;
  final String? assignedRescuerName;
  final DateTime? createdAt;
  final DateTime? acceptedAt;
  final DateTime? reachedAt;
  final DateTime? resolutionRequestedAt;
  final DateTime? resolvedAt;
  final DateTime? lastLocationUpdatedAt;

  SosRequest({
    required this.id,
    required this.victimId,
    required this.victimName,
    required this.phoneNumber,
    required this.locationName,
    required this.latitude,
    required this.longitude,
    required this.emergencyNote,
    required this.peopleCount,
    required this.urgencyLevel,
    required this.status,
    this.assignedRescuerId,
    this.assignedRescuerName,
    this.createdAt,
    this.acceptedAt,
    this.reachedAt,
    this.resolutionRequestedAt,
    this.resolvedAt,
    this.lastLocationUpdatedAt,
  });

  factory SosRequest.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;

    DateTime? toDate(dynamic value) {
      if (value == null) return null;
      if (value is Timestamp) return value.toDate();
      return null;
    }

    return SosRequest(
      id: doc.id,
      victimId: data['victimId'] ?? '',
      victimName: data['victimName'] ?? '',
      phoneNumber: data['phoneNumber'] ?? '',
      locationName: data['locationName'] ?? 'Unknown location',
      latitude: (data['latitude'] ?? 0).toDouble(),
      longitude: (data['longitude'] ?? 0).toDouble(),
      emergencyNote: data['emergencyNote'] ?? '',
      peopleCount: data['peopleCount'] ?? 1,
      urgencyLevel: data['urgencyLevel'] ?? 'high',
      status: data['status'] ?? 'pending',
      assignedRescuerId: data['assignedRescuerId'],
      assignedRescuerName: data['assignedRescuerName'],
      createdAt: toDate(data['createdAt']),
      acceptedAt: toDate(data['acceptedAt']),
      reachedAt: toDate(data['reachedAt']),
      resolutionRequestedAt: toDate(data['resolutionRequestedAt']),
      resolvedAt: toDate(data['resolvedAt']),
      lastLocationUpdatedAt: toDate(data['lastLocationUpdatedAt']),
    );
  }
}