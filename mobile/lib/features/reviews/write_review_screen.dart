import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../providers/services.dart';
import '../../providers/session.dart';
import '../../services/firebase_refs.dart';
import '../../widgets/states.dart';

class WriteReviewScreen extends ConsumerStatefulWidget {
  const WriteReviewScreen({super.key, required this.listingId});

  final String listingId;

  @override
  ConsumerState<WriteReviewScreen> createState() => _WriteReviewScreenState();
}

class _WriteReviewScreenState extends ConsumerState<WriteReviewScreen> {
  final _text = TextEditingController();
  int _rating = 0;
  bool _saving = false;
  String _error = '';

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final profile = session.profile;
    if (profile == null) return;
    if (_rating < 1) {
      setState(() => _error = 'Choose a star rating.');
      return;
    }
    if (_text.text.trim().length < 3) {
      setState(() => _error = 'Write at least a few words about your experience.');
      return;
    }
    setState(() {
      _saving = true;
      _error = '';
    });
    try {
      await ref.read(reviewServiceProvider).addReview(
            listingId: widget.listingId,
            studentId: profile.uid,
            studentName: profile.name,
            rating: _rating.toDouble(),
            text: _text.text,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Review posted. Thank you for helping other students.')));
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
      appBar: AppBar(title: const Text('Write a review')),
      body: verified
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('Your honest experience helps other students choose safely.', style: TextStyle(color: muted)),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (index) {
                    return IconButton(
                      tooltip: '${index + 1} star',
                      onPressed: () => setState(() => _rating = index + 1),
                      icon: Icon(index < _rating ? Icons.star_rounded : Icons.star_border_rounded, color: warning, size: 36),
                    );
                  }),
                ),
                const SizedBox(height: 8),
                if (_error.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: const Color(0xFFFDECEA), borderRadius: BorderRadius.circular(10)),
                    child: Text(_error, style: const TextStyle(color: danger, fontSize: 12)),
                  ),
                TextField(
                  controller: _text,
                  maxLines: 6,
                  maxLength: 2000,
                  decoration: const InputDecoration(labelText: 'Your review', hintText: 'Was the room as described? How was the landlord?'),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: const Color(0xFFFFF7E8), borderRadius: BorderRadius.circular(10)),
                  child: const Text('AI review authenticity check: pending. The NLP module is planned for a later part.',
                      style: TextStyle(fontSize: 11, color: ink)),
                ),
                const SizedBox(height: 12),
                FilledButton(onPressed: _saving ? null : _submit, child: Text(_saving ? 'Posting…' : 'Post review')),
              ],
            )
          : const EmptyState(
              icon: Icons.mark_email_unread_outlined,
              title: 'Verify your email first',
              body: 'Verify your email before writing a review. Then open this page again.',
            ),
    );
  }
}
