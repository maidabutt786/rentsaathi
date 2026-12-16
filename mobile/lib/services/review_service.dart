import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/visit.dart';
import 'firebase_refs.dart';

class ReviewService {
  CollectionReference<Map<String, dynamic>> get _reviews => firestore.collection('reviews');

  Stream<List<Review>> watchForListing(String listingId) {
    return _reviews.where('listingId', isEqualTo: listingId).snapshots().map((snapshot) {
      final items = snapshot.docs
          .map((doc) => Review.fromMap(doc.id, doc.data()))
          .where((review) => review.status != 'removed')
          .toList();
      items.sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
      return items;
    });
  }

  Future<void> addReview({
    required String listingId,
    required String studentId,
    required String studentName,
    required double rating,
    required String text,
  }) async {
    await _reviews.add({
      'listingId': listingId,
      'studentId': studentId,
      'studentName': studentName,
      'rating': rating,
      'text': text.trim(),
      'ai': null,
      'status': 'active',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> reportReview(String id, String reason) async {
    final clean = reason.trim();
    await _reviews.doc(id).update({
      'reported': true,
      'reportReason': clean.length > 500 ? clean.substring(0, 500) : clean,
    });
  }
}
