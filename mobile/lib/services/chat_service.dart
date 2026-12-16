import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/chat.dart';
import 'firebase_refs.dart';

class ChatService {
  CollectionReference<Map<String, dynamic>> get _chats => firestore.collection('chats');

  Stream<List<Chat>> watchChats(String uid) {
    return _chats.where('participants', arrayContains: uid).snapshots().map((snapshot) {
      final items = snapshot.docs.map((doc) => Chat.fromMap(doc.id, doc.data())).toList();
      items.sort((a, b) => (b.updatedAt ?? DateTime(0)).compareTo(a.updatedAt ?? DateTime(0)));
      return items;
    });
  }

  Stream<List<ChatMessage>> watchMessages(String chatId) {
    return _chats
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => ChatMessage.fromMap(doc.id, doc.data())).toList());
  }

  Future<String> ensureChat({
    required String studentId,
    required String studentName,
    required String landlordId,
    required String landlordName,
    required String listingId,
    required String listingTitle,
  }) async {
    final existing = await _chats.where('participants', arrayContains: studentId).get();
    for (final doc in existing.docs) {
      final participants = (doc.data()['participants'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList();
      if (participants.contains(landlordId)) return doc.id;
    }
    final reference = await _chats.add({
      'participants': [studentId, landlordId],
      'participantNames': {studentId: studentName, landlordId: landlordName},
      'listingId': listingId,
      'listingTitle': listingTitle,
      'lastMessage': '',
      'unread': {studentId: 0, landlordId: 0},
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return reference.id;
  }

  Future<void> sendMessage({required String chatId, required String senderId, required String text}) async {
    final clean = text.trim();
    if (clean.isEmpty) return;
    final chat = await _chats.doc(chatId).get();
    final participants = (chat.data()?['participants'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList();
    final other = participants.firstWhere((id) => id != senderId, orElse: () => '');
    await _chats.doc(chatId).collection('messages').add({
      'senderId': senderId,
      'text': clean,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _chats.doc(chatId).update({
      'lastMessage': clean,
      'updatedAt': FieldValue.serverTimestamp(),
      if (other.isNotEmpty) 'unread.$other': FieldValue.increment(1),
      'unread.$senderId': 0,
    });
  }

  Future<void> markRead(String chatId, String uid) async {
    await _chats.doc(chatId).update({'unread.$uid': 0});
  }
}
