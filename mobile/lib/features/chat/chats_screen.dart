import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../models/chat.dart';
import '../../providers/services.dart';
import '../../providers/session.dart';
import '../../widgets/states.dart';

class ChatsScreen extends ConsumerWidget {
  const ChatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = session.user?.uid;
    if (uid == null) return const Center(child: CircularProgressIndicator());
    return Scaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: StreamBuilder<List<Chat>>(
        stream: ref.read(chatServiceProvider).watchChats(uid),
        builder: (context, snapshot) {
          if (snapshot.hasError) return ErrorState(message: snapshot.error.toString());
          if (!snapshot.hasData) return const LoadingList();
          final chats = snapshot.data!;
          if (chats.isEmpty) {
            return const EmptyState(
              icon: Icons.chat_bubble_outline,
              title: 'No conversations yet',
              body: 'Open a listing and tap Chat to ask the landlord a question.',
            );
          }
          return RefreshIndicator(
            onRefresh: () async {},
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: chats.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final chat = chats[index];
                final unread = chat.unreadFor(uid);
                return Card(
                  child: ListTile(
                    onTap: () => context.push('/chats/${chat.id}'),
                    leading: CircleAvatar(
                      backgroundColor: const Color(0xFFFBE7EB),
                      child: Text(chat.otherName(uid).isEmpty ? '?' : chat.otherName(uid).characters.first.toUpperCase(),
                          style: const TextStyle(color: crimson, fontWeight: FontWeight.w800)),
                    ),
                    title: Text(chat.otherName(uid), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    subtitle: Text(chat.lastMessage.isEmpty ? 'Start the conversation' : chat.lastMessage,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: muted)),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (chat.updatedAt != null)
                          Text(DateFormat('d MMM').format(chat.updatedAt!.toLocal()), style: const TextStyle(color: muted, fontSize: 10)),
                        if (unread > 0)
                          Container(
                            margin: const EdgeInsets.only(top: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: crimson, borderRadius: BorderRadius.circular(99)),
                            child: Text('$unread', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
