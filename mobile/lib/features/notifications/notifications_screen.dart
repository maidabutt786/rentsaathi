import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../models/chat.dart';
import '../../models/visit.dart';
import '../../providers/services.dart';
import '../../providers/session.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = session.profile;
    if (profile == null) return const Center(child: CircularProgressIndicator());
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Messages', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
          StreamBuilder<List<Chat>>(
            stream: ref.read(chatServiceProvider).watchChats(profile.uid),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator());
              final unread = snapshot.data!.where((chat) => chat.unreadFor(profile.uid) > 0).toList();
              if (unread.isEmpty) return const _Line(text: 'No unread messages.', icon: Icons.check_circle_outline, color: success);
              return Column(
                children: unread.map((chat) => _Line(
                      text: '${chat.otherName(profile.uid)} sent you ${chat.unreadFor(profile.uid)} message(s).',
                      icon: Icons.chat_bubble_outline,
                      color: crimson,
                      onTap: () => context.push('/chats/${chat.id}'),
                    )).toList(),
              );
            },
          ),
          const SizedBox(height: 18),
          const Text('Visit requests', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
          StreamBuilder<List<VisitRequest>>(
            stream: profile.isLandlord
                ? ref.read(visitServiceProvider).watchForLandlord(profile.uid)
                : ref.read(visitServiceProvider).watchForStudent(profile.uid),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator());
              final pending = snapshot.data!.where((visit) => visit.status != 'completed' && visit.status != 'declined').toList();
              if (pending.isEmpty) return const _Line(text: 'No open visit requests.', icon: Icons.event_available_outlined, color: muted);
              return Column(
                children: pending.map((visit) => _Line(
                      text: '${visit.listingTitle}: visit ${visit.status} on ${visit.preferredDate} at ${visit.preferredTime}.',
                      icon: Icons.event_outlined,
                      color: visit.status == 'approved' ? success : warning,
                      onTap: () => context.go('/visits'),
                    )).toList(),
              );
            },
          ),
          const SizedBox(height: 18),
          const Text('Listing status', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
          if (profile.isLandlord)
            StreamBuilder(
              stream: ref.read(listingServiceProvider).watchOwnerListings(profile.uid),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator());
                final paused = snapshot.data!.where((listing) => listing.status != 'active').toList();
                if (paused.isEmpty) return const _Line(text: 'All your listings are active.', icon: Icons.check_circle_outline, color: success);
                return Column(
                  children: paused.map((listing) => _Line(
                        text: '${listing.title} is ${listing.status}.',
                        icon: Icons.pause_circle_outline,
                        color: warning,
                        onTap: () => context.push('/landlord/listings/${listing.id}/edit'),
                      )).toList(),
                );
              },
            )
          else
            const _Line(text: 'Listing status alerts are for landlords.', icon: Icons.info_outline, color: muted),
          const SizedBox(height: 20),
          const Text('Push notifications are optional and not enabled yet. This centre updates live from your account.',
              style: TextStyle(color: muted, fontSize: 10)),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.text, required this.icon, required this.color, this.onTap});

  final String text;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(top: 6),
      child: ListTile(
        dense: true,
        leading: Icon(icon, color: color, size: 20),
        title: Text(text, style: const TextStyle(fontSize: 12)),
        trailing: onTap == null ? null : const Icon(Icons.chevron_right, size: 18),
        onTap: onTap,
      ),
    );
  }
}
