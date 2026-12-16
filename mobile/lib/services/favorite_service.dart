import 'package:cloud_firestore/cloud_firestore.dart';

import 'firebase_refs.dart';

class FavoriteService {
  CollectionReference<Map<String, dynamic>> get _favorites => firestore.collection('favorites');

  Stream<Set<String>> watchIds(String uid) {
    return _favorites.where('studentId', isEqualTo: uid).snapshots().map((snapshot) {
      return snapshot.docs.map((doc) => (doc.data()['listingId'] ?? '').toString()).where((id) => id.isNotEmpty).toSet();
    });
  }

  Future<bool> toggle({required String uid, required String listingId}) async {
    final existing = await _favorites
        .where('studentId', isEqualTo: uid)
        .where('listingId', isEqualTo: listingId)
        .limit(1)
        .get();
    if (existing.docs.isNotEmpty) {
      await existing.docs.first.reference.delete();
      return false;
    }
    await _favorites.add({
      'studentId': uid,
      'listingId': listingId,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return true;
  }
}
