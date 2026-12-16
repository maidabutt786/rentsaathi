import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../providers/services.dart';
import '../../providers/session.dart';
import '../../services/firebase_refs.dart';
import '../../widgets/states.dart';

class RequestVisitScreen extends ConsumerStatefulWidget {
  const RequestVisitScreen({super.key, required this.listingId});

  final String listingId;

  @override
  ConsumerState<RequestVisitScreen> createState() => _RequestVisitScreenState();
}

class _RequestVisitScreenState extends ConsumerState<RequestVisitScreen> {
  DateTime? _date;
  TimeOfDay? _time;
  final _note = TextEditingController();
  bool _saving = false;
  String _error = '';

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final profile = session.profile;
    if (profile == null) return;
    if (_date == null || _time == null) {
      setState(() => _error = 'Choose a date and a time for the visit.');
      return;
    }
    setState(() {
      _saving = true;
      _error = '';
    });
    final timeText = _time!.format(context);
    try {
      final listing = await ref.read(listingServiceProvider).fetchById(widget.listingId);
      if (listing == null) throw Exception('Listing not found.');
      await ref.read(visitServiceProvider).request(
            listingId: listing.id,
            listingTitle: listing.title,
            studentId: profile.uid,
            studentName: profile.name,
            landlordId: listing.ownerId,
            preferredDate: DateFormat('yyyy-MM-dd').format(_date!),
            preferredTime: timeText,
            note: _note.text,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Visit request sent. The landlord will answer soon.')));
        context.pop();
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final verified = auth.currentUser?.emailVerified ?? false;
    return Scaffold(
      appBar: AppBar(title: const Text('Request a visit')),
      body: verified
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('Pick a time that works for you. The landlord can approve, decline or suggest another time.',
                    style: TextStyle(color: muted, height: 1.4)),
                const SizedBox(height: 16),
                if (_error.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: const Color(0xFFFDECEA), borderRadius: BorderRadius.circular(10)),
                    child: Text(_error, style: const TextStyle(color: danger, fontSize: 12)),
                  ),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.event_outlined),
                    title: Text(_date == null ? 'Choose a date' : DateFormat('EEEE, d MMMM yyyy').format(_date!)),
                    onTap: () async {
                      final now = DateTime.now();
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _date ?? now.add(const Duration(days: 1)),
                        firstDate: now,
                        lastDate: now.add(const Duration(days: 60)),
                      );
                      if (picked != null) setState(() => _date = picked);
                    },
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.schedule_outlined),
                    title: Text(_time == null ? 'Choose a time' : _time!.format(context)),
                    onTap: () async {
                      final picked = await showTimePicker(context: context, initialTime: _time ?? const TimeOfDay(hour: 16, minute: 0));
                      if (picked != null) setState(() => _time = picked);
                    },
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _note,
                  maxLines: 3,
                  maxLength: 300,
                  decoration: const InputDecoration(labelText: 'Note for the landlord (optional)', hintText: 'I am a student at UOG and would like to see the room.'),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _saving ? null : _submit,
                  child: Text(_saving ? 'Sending…' : 'Send visit request'),
                ),
              ],
            )
          : const EmptyState(
              icon: Icons.mark_email_unread_outlined,
              title: 'Verify your email first',
              body: 'Open the verification link we emailed you. Then come back to request a visit.',
            ),
    );
  }
}
