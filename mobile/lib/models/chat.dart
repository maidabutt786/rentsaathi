import 'listing.dart';

class Chat {
  const Chat({
    required this.id,
    required this.participants,
    this.participantNames = const {},
    this.listingId = '',
    this.listingTitle = '',
    this.lastMessage = '',
    this.updatedAt,
    this.unread = const {},
  });

  final String id;
  final List<String> participants;
  final Map<String, String> participantNames;
  final String listingId;
  final String listingTitle;
  final String lastMessage;
  final DateTime? updatedAt;
  final Map<String, int> unread;

  String otherName(String uid) {
    final other = participants.firstWhere((id) => id != uid, orElse: () => '');
    return participantNames[other] ?? 'RentSaathi user';
  }

  int unreadFor(String uid) => unread[uid] ?? 0;

  factory Chat.fromMap(String id, Map<String, dynamic> data) {
    return Chat(
      id: id,
      participants: (data['participants'] as List<dynamic>? ?? const []).map((item) => item.toString()).toList(),
      participantNames: data['participantNames'] is Map
          ? (data['participantNames'] as Map).map((key, value) => MapEntry(key.toString(), value.toString()))
          : const {},
      listingId: (data['listingId'] ?? '').toString(),
      listingTitle: (data['listingTitle'] ?? '').toString(),
      lastMessage: (data['lastMessage'] ?? '').toString(),
      updatedAt: readDate(data['updatedAt']),
      unread: data['unread'] is Map
          ? (data['unread'] as Map).map((key, value) => MapEntry(key.toString(), readInt(value)))
          : const {},
    );
  }
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.text,
    this.createdAt,
  });

  final String id;
  final String senderId;
  final String text;
  final DateTime? createdAt;

  factory ChatMessage.fromMap(String id, Map<String, dynamic> data) {
    return ChatMessage(
      id: id,
      senderId: (data['senderId'] ?? '').toString(),
      text: (data['text'] ?? '').toString(),
      createdAt: readDate(data['createdAt']),
    );
  }
}
