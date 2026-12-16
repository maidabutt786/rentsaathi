import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../models/chat.dart';
import '../../providers/services.dart';
import '../../providers/session.dart';
import '../../services/firebase_refs.dart';
import '../../widgets/states.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.chatId});

  final String chatId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  bool _sending = false;
  bool _marked = false;

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final uid = session.user?.uid;
    if (uid == null || _text.text.trim().isEmpty) return;
    setState(() => _sending = true);
    try {
      await ref.read(chatServiceProvider).sendMessage(chatId: widget.chatId, senderId: uid, text: _text.text);
      _text.clear();
      if (_scroll.hasClients) {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Message not sent: $error')));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = session.user?.uid;
    final verified = auth.currentUser?.emailVerified ?? false;
    if (uid == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (!_marked) {
      _marked = true;
      ref.read(chatServiceProvider).markRead(widget.chatId, uid);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Conversation')),
      body: Column(
        children: [
          if (!verified) VerifyEmailBanner(onResend: _resend, message: 'Verify your email before sending messages.'),
          Expanded(
            child: StreamBuilder<List<ChatMessage>>(
              stream: ref.read(chatServiceProvider).watchMessages(widget.chatId),
              builder: (context, snapshot) {
                if (snapshot.hasError) return ErrorState(message: snapshot.error.toString());
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                final messages = snapshot.data!;
                if (messages.isEmpty) {
                  return const EmptyState(icon: Icons.waving_hand_outlined, title: 'Say hello', body: 'Ask about the room, the rent or the visit time.');
                }
                return ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.all(12),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    final mine = message.senderId == uid;
                    return Align(
                      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.76),
                        decoration: BoxDecoration(
                          color: mine ? crimson : Colors.white,
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(14),
                            topRight: const Radius.circular(14),
                            bottomLeft: Radius.circular(mine ? 14 : 3),
                            bottomRight: Radius.circular(mine ? 3 : 14),
                          ),
                          border: mine ? null : Border.all(color: line),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(message.text, style: TextStyle(color: mine ? Colors.white : ink, height: 1.35)),
                            if (message.createdAt != null)
                              Text(DateFormat('h:mm a').format(message.createdAt!.toLocal()),
                                  style: TextStyle(color: mine ? Colors.white70 : muted, fontSize: 9)),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _text,
                      enabled: verified,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      maxLength: 4000,
                      decoration: const InputDecoration(hintText: 'Write a message…', counterText: ''),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Send message',
                    onPressed: verified && !_sending ? _send : null,
                    icon: _sending
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _resend() async {
    try {
      await ref.read(authServiceProvider).resendVerification();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Verification email sent.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }
}
