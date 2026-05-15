import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../models/flood_report.dart';

class FloodReportService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  Future<String> uploadReportImage({
    required File imageFile,
    required String userId,
  }) async {
    final fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';

    final ref = _storage
        .ref()
        .child('flood_report_images')
        .child(userId)
        .child(fileName);

    await ref.putFile(imageFile);

    return await ref.getDownloadURL();
  }

  Future<void> submitFloodReport(FloodReport report) async {
    await _firestore.collection('flood_reports').add({
      ...report.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> voteConfirm({
    required String reportId,
    required String userId,
  }) async {
    final docRef = _firestore.collection('flood_reports').doc(reportId);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);

      if (!snapshot.exists) return;

      final data = snapshot.data() as Map<String, dynamic>;

      final List<String> confirmedBy =
          List<String>.from(data['confirmedBy'] ?? []);

      final List<String> deniedBy =
          List<String>.from(data['deniedBy'] ?? []);

      if (confirmedBy.contains(userId)) {
        confirmedBy.remove(userId);
      } else {
        deniedBy.remove(userId);
        confirmedBy.add(userId);
      }

      transaction.update(docRef, {
        'confirmedBy': confirmedBy,
        'deniedBy': deniedBy,
        'confirmCount': confirmedBy.length,
        'denyCount': deniedBy.length,
      });
    });
  }

  Future<void> voteDeny({
    required String reportId,
    required String userId,
  }) async {
    final docRef = _firestore.collection('flood_reports').doc(reportId);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);

      if (!snapshot.exists) return;

      final data = snapshot.data() as Map<String, dynamic>;

      final List<String> confirmedBy =
          List<String>.from(data['confirmedBy'] ?? []);

      final List<String> deniedBy =
          List<String>.from(data['deniedBy'] ?? []);

      if (deniedBy.contains(userId)) {
        deniedBy.remove(userId);
      } else {
        confirmedBy.remove(userId);
        deniedBy.add(userId);
      }

      transaction.update(docRef, {
        'confirmedBy': confirmedBy,
        'deniedBy': deniedBy,
        'confirmCount': confirmedBy.length,
        'denyCount': deniedBy.length,
      });
    });
  }
}