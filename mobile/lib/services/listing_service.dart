import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

import '../models/listing.dart';
import 'firebase_refs.dart';

class ListingService {
  CollectionReference<Map<String, dynamic>> get _listings => firestore.collection('listings');

  Future<List<Listing>> search({
    String keyword = '',
    double? minPrice,
    double? maxPrice,
    String roomType = '',
    String genderRule = '',
    String universityId = '',
    double? maxDistance,
    String sort = 'newest',
    int limit = 200,
  }) async {
    final snapshot = await _listings
        .where('status', isEqualTo: 'active')
        .limit(limit)
        .get(const GetOptions(source: Source.serverAndCache));
    final items = snapshot.docs.map((doc) => Listing.fromMap(doc.id, doc.data())).where((listing) {
      if (keyword.trim().isNotEmpty) {
        final haystack = '${listing.title} ${listing.description} ${listing.city} ${listing.address}'.toLowerCase();
        if (!keyword.toLowerCase().split(RegExp(r'\s+')).every(haystack.contains)) return false;
      }
      if (minPrice != null && listing.price < minPrice) return false;
      if (maxPrice != null && listing.price > maxPrice) return false;
      if (roomType.isNotEmpty && listing.roomType != roomType) return false;
      if (genderRule.isNotEmpty && listing.genderRule != genderRule) return false;
      if (universityId.isNotEmpty && listing.universityId != universityId) return false;
      if (maxDistance != null && listing.distanceToUniversityKm > maxDistance) return false;
      return true;
    }).toList();

    switch (sort) {
      case 'price_asc':
        items.sort((a, b) => a.price.compareTo(b.price));
      case 'price_desc':
        items.sort((a, b) => b.price.compareTo(a.price));
      case 'distance':
        items.sort((a, b) => a.distanceToUniversityKm.compareTo(b.distanceToUniversityKm));
      case 'popular':
        items.sort((a, b) => b.viewCount.compareTo(a.viewCount));
      case 'oldest':
        items.sort((a, b) => (a.createdAt ?? DateTime(0)).compareTo(b.createdAt ?? DateTime(0)));
      default:
        items.sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
    }
    return items;
  }

  Stream<Listing?> watchById(String id) {
    return _listings.doc(id).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      return Listing.fromMap(snapshot.id, snapshot.data() ?? const {});
    });
  }

  Future<Listing?> fetchById(String id) async {
    final snapshot = await _listings.doc(id).get();
    if (!snapshot.exists) return null;
    return Listing.fromMap(snapshot.id, snapshot.data() ?? const {});
  }

  Stream<List<Listing>> watchOwnerListings(String uid) {
    return _listings.where('ownerId', isEqualTo: uid).snapshots().map((snapshot) {
      final items = snapshot.docs.map((doc) => Listing.fromMap(doc.id, doc.data())).toList();
      items.sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
      return items;
    });
  }

  Future<String> createListing(Listing listing) async {
    final reference = await _listings.add({
      ...listing.toCreateMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    return reference.id;
  }

  Future<void> updateListing(String id, Map<String, dynamic> values) async {
    await _listings.doc(id).update({...values, 'updatedAt': FieldValue.serverTimestamp()});
  }

  Future<void> deleteListing(String id) => _listings.doc(id).delete();

  Future<void> setStatus(String id, String status) => _listings.doc(id).update({'status': status});

  Future<void> incrementView(String id) async {
    try {
      await functions.httpsCallable('incrementListingView').call({'listingId': id});
    } catch (_) {
      // A view counter must never block reading a listing.
    }
  }

  Future<List<Listing>> fetchByIds(List<String> ids) async {
    final unique = ids.where((id) => id.isNotEmpty).toSet().toList();
    final results = <Listing>[];
    for (var index = 0; index < unique.length; index += 10) {
      final chunk = unique.sublist(index, index + 10 > unique.length ? unique.length : index + 10);
      final snapshot = await _listings.where(FieldPath.documentId, whereIn: chunk).get();
      results.addAll(snapshot.docs.map((doc) => Listing.fromMap(doc.id, doc.data())));
    }
    return results;
  }

  Future<List<String>> uploadImages(
    List<XFile> files,
    String uid, {
    void Function(int done, int total)? onProgress,
  }) async {
    final urls = <String>[];
    for (var index = 0; index < files.length; index++) {
      final file = files[index];
      final Uint8List bytes = await file.readAsBytes();
      if (bytes.length > 8 * 1024 * 1024) {
        throw Exception('${file.name} is too large. Keep photos under 8 MB.');
      }
      final safeName = file.name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final reference = storage.ref('listings/$uid/drafts/${DateTime.now().millisecondsSinceEpoch}-$index-$safeName');
      final task = reference.putData(bytes, SettableMetadata(contentType: file.mimeType ?? 'image/jpeg'));
      final snapshot = await task;
      urls.add(await snapshot.ref.getDownloadURL());
      onProgress?.call(index + 1, files.length);
    }
    return urls;
  }

  Future<AiAnalysis> analyzeImages({
    required List<String> imageUrls,
    String? listingId,
    Map<String, dynamic> metadata = const {},
  }) async {
    final result = await functions.httpsCallable('analyzeImages').call({
      'imageUrls': imageUrls.take(10).toList(),
      'listingId': listingId,
      'metadata': metadata,
    });
    return AiAnalysis.fromMap(Map<String, dynamic>.from(result.data as Map));
  }

  Future<AiAnalysis> rerunAnalysis(String listingId) async {
    final result = await functions.httpsCallable('rerunListingAnalysis').call({'listingId': listingId});
    return AiAnalysis.fromMap({...Map<String, dynamic>.from(result.data as Map), 'status': 'done'});
  }
}
