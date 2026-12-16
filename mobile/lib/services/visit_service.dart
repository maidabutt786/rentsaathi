import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/visit.dart';
import 'firebase_refs.dart';

class VisitService {
  CollectionReference<Map<String, dynamic>> get _visits => firestore.collection('visitRequests');

  Stream<List<VisitRequest>> watchForStudent(String uid) => _watch('studentId', uid);

  Stream<List<VisitRequest>> watchForLandlord(String uid) => _watch('landlordId', uid);

  Stream<List<VisitRequest>> _watch(String field, String uid) {
    return _visits.where(field, isEqualTo: uid).snapshots().map((snapshot) {
      final items = snapshot.docs.map((doc) => VisitRequest.fromMap(doc.id, doc.data())).toList();
      items.sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
      return items;
    });
  }

  Future<void> request({
    required String listingId,
    required String listingTitle,
    required String studentId,
    required String studentName,
    required String landlordId,
    required String preferredDate,
    required String preferredTime,
    String note = '',
  }) async {
    await _visits.add({
      'listingId': listingId,
      'listingTitle': listingTitle,
      'studentId': studentId,
      'studentName': studentName,
      'landlordId': landlordId,
      'preferredDate': preferredDate,
      'preferredTime': preferredTime,
      'note': note.trim(),
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> setStatus(String id, String status) async {
    await _visits.doc(id).update({'status': status, 'updatedAt': FieldValue.serverTimestamp()});
  }
}
