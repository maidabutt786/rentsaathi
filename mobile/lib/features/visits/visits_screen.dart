import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../models/visit.dart';
import '../../providers/services.dart';
import '../../providers/session.dart';
import '../../widgets/brand.dart';
import '../../widgets/states.dart';

class VisitsScreen extends ConsumerWidget {
  const VisitsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = session.profile;
    if (profile == null) return const Center(child: CircularProgressIndicator());
    final stream = profile.isLandlord
        ? ref.read(visitServiceProvider).watchForLandlord(profile.uid)
        : ref.read(visitServiceProvider).watchForStudent(profile.uid);
    return Scaffold(
      appBar: AppBar(title: Text(profile.isLandlord ? 'Visit requests' : 'My visits')),
      body: StreamBuilder<List<VisitRequest>>(
        stream: stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) return ErrorState(message: snapshot.error.toString());
          if (!snapshot.hasData) return const LoadingList();
          final visits = snapshot.data!;
          if (visits.isEmpty) {
            return EmptyState(
              icon: Icons.event_busy_outlined,
              title: profile.isLandlord ? 'No visit requests yet' : 'No visits booked yet',
              body: profile.isLandlord
                  ? 'Students who request a visit will appear here.'
                  : 'Open a listing and tap Visit to request a physical viewing.',
              action: profile.isLandlord ? null : OutlinedButton(onPressed: () => context.go('/explore'), child: const Text('Browse rooms')),
            );
          }
          return RefreshIndicator(
            onRefresh: () async {},
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: visits.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) => _VisitTile(visit: visits[index], landlord: profile.isLandlord),
            ),
          );
        },
      ),
    );
  }
}

class _VisitTile extends ConsumerStatefulWidget {
  const _VisitTile({required this.visit, required this.landlord});

  final VisitRequest visit;
  final bool landlord;

  @override
  ConsumerState<_VisitTile> createState() => _VisitTileState();
}

class _VisitTileState extends ConsumerState<_VisitTile> {
  bool _busy = false;

  Future<void> _set(String status) async {
    setState(() => _busy = true);
    try {
      await ref.read(visitServiceProvider).setStatus(widget.visit.id, status);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Color get _color => switch (widget.visit.status) {
        'approved' => success,
        'declined' => danger,
        'completed' => brown,
        _ => warning,
      };

  @override
  Widget build(BuildContext context) {
    final visit = widget.visit;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(visit.listingTitle.isEmpty ? 'Listing ${visit.listingId}' : visit.listingTitle, style: const TextStyle(fontWeight: FontWeight.w700))),
                StatusPill(label: visit.status, color: _color),
              ],
            ),
            const SizedBox(height: 4),
            Text('${visit.preferredDate} at ${visit.preferredTime}', style: const TextStyle(color: muted, fontSize: 12)),
            if (widget.landlord) Text('Student: ${visit.studentName}', style: const TextStyle(color: muted, fontSize: 12)),
            if (visit.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(visit.note, style: const TextStyle(fontSize: 12))),
            if (visit.createdAt != null)
              Text('Requested ${DateFormat('d MMM, h:mm a').format(visit.createdAt!.toLocal())}', style: const TextStyle(color: muted, fontSize: 10)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                if (widget.landlord && visit.status == 'pending') ...[
                  OutlinedButton(onPressed: _busy ? null : () => _set('approved'), child: const Text('Approve')),
                  OutlinedButton(onPressed: _busy ? null : () => _set('declined'), child: const Text('Decline')),
                ],
                if (widget.landlord && visit.status == 'approved')
                  FilledButton(onPressed: _busy ? null : () => _set('completed'), child: const Text('Mark completed')),
                if (!widget.landlord && visit.status == 'approved')
                  FilledButton(onPressed: _busy ? null : () => _set('completed'), child: const Text('I completed the visit')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
