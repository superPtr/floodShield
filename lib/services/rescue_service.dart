import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/sos_request.dart';

class RescueService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference get sosCollection => _firestore.collection('sos_requests');

  Future<String> createSos({
    required String victimId,
    required String victimName,
    required String phoneNumber,
    required String locationName,
    required double latitude,
    required double longitude,
    required String emergencyNote,
    required int peopleCount,
    required String urgencyLevel,
  }) async {
    final docRef = await sosCollection.add({
      'victimId': victimId,
      'victimName': victimName,
      'phoneNumber': phoneNumber,
      'locationName': locationName,
      'latitude': latitude,
      'longitude': longitude,
      'emergencyNote': emergencyNote,
      'peopleCount': peopleCount,
      'urgencyLevel': urgencyLevel,
      'status': 'pending',
      'assignedRescuerId': null,
      'assignedRescuerName': null,
      'createdAt': FieldValue.serverTimestamp(),
      'acceptedAt': null,
      'reachedAt': null,
      'resolutionRequestedAt': null,
      'resolvedAt': null,
      'lastLocationUpdatedAt': FieldValue.serverTimestamp(),
    });

    return docRef.id;
  }

  Stream<List<SosRequest>> getActiveSos() {
    return sosCollection
        .where(
          'status',
          whereIn: [
            'pending',
            'responding',
            'reached',
            'resolution_requested',
          ],
        )
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            return data['createdAt'] != null;
          })
          .map((doc) => SosRequest.fromDoc(doc))
          .toList();
    });
  }

  Stream<SosRequest> getSosById(String sosId) {
    return sosCollection.doc(sosId).snapshots().map((doc) {
      return SosRequest.fromDoc(doc);
    });
  }

  Future<SosRequest?> getUserActiveSos(String userId) async {
    final snapshot = await sosCollection
        .where('victimId', isEqualTo: userId)
        .where(
          'status',
          whereIn: [
            'pending',
            'responding',
            'reached',
            'resolution_requested',
          ],
        )
        .limit(1)
        .get();

    if (snapshot.docs.isEmpty) return null;

    return SosRequest.fromDoc(snapshot.docs.first);
  }

  Future<void> acceptSos({
    required String sosId,
    required String rescuerId,
    required String rescuerName,
  }) async {
    await sosCollection.doc(sosId).update({
      'status': 'responding',
      'assignedRescuerId': rescuerId,
      'assignedRescuerName': rescuerName,
      'acceptedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateSosStatus({
    required String sosId,
    required String status,
  }) async {
    final data = <String, dynamic>{'status': status};

    if (status == 'reached') {
      data['reachedAt'] = FieldValue.serverTimestamp();
    }

    if (status == 'resolution_requested') {
      data['resolutionRequestedAt'] = FieldValue.serverTimestamp();
    }

    if (status == 'resolved') {
      data['resolvedAt'] = FieldValue.serverTimestamp();
    }

    await sosCollection.doc(sosId).update(data);
  }

  Future<void> cancelSos(String sosId) async {
    await sosCollection.doc(sosId).update({
      'status': 'cancelled',
    });
  }

  Future<void> updateVictimLocation({
    required String sosId,
    required double latitude,
    required double longitude,
  }) async {
    await sosCollection.doc(sosId).update({
      'latitude': latitude,
      'longitude': longitude,
      'lastLocationUpdatedAt': FieldValue.serverTimestamp(),
    });
  }
}