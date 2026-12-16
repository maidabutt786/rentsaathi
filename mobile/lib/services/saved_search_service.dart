import 'package:cloud_firestore/cloud_firestore.dart';

import 'firebase_refs.dart';

class SavedSearchService {
  Future<void> save(String uid, Map<String, dynamic> search) async {
    final clean = {
      ...search,
      'id': DateTime.now().millisecondsSinceEpoch.toString(),
      'createdAt': DateTime.now().toIso8601String(),
    };
    await firestore.collection('users').doc(uid).update({
      'savedSearches': FieldValue.arrayUnion([clean]),
    });
  }

  Future<void> remove(String uid, Map<String, dynamic> search) async {
    await firestore.collection('users').doc(uid).update({
      'savedSearches': FieldValue.arrayRemove([search]),
    });
  }
}
