import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme.dart';
import '../../providers/session.dart';
import '../../services/firebase_refs.dart';
import '../../widgets/brand.dart';

class VerificationScreen extends ConsumerStatefulWidget {
  const VerificationScreen({super.key});

  @override
  ConsumerState<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends ConsumerState<VerificationScreen> {
  final List<XFile> _files = [];
  bool _saving = false;
  String _progress = '';

  Future<void> _pick() async {
    final picked = await ImagePicker().pickMultiImage(imageQuality: 75, maxWidth: 1800);
    if (picked.isNotEmpty) setState(() => _files.addAll(picked.take(6 - _files.length)));
  }

  Future<void> _submit() async {
    final profile = session.profile;
    if (profile == null || _files.isEmpty) return;
    setState(() {
      _saving = true;
      _progress = 'Uploading documents…';
    });
    try {
      final urls = <String>[];
      for (var index = 0; index < _files.length; index++) {
        final file = _files[index];
        final bytes = await file.readAsBytes();
        if (bytes.length > 10 * 1024 * 1024) throw Exception('${file.name} is larger than 10 MB.');
        final safe = file.name.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
        final reference = storage.ref('verification/${profile.uid}/${DateTime.now().millisecondsSinceEpoch}-$index-$safe');
        final snapshot = await reference.putData(bytes, SettableMetadata(contentType: file.mimeType ?? 'image/jpeg'));
        urls.add(await snapshot.ref.getDownloadURL());
        setState(() => _progress = 'Uploaded ${index + 1} of ${_files.length}…');
      }
      final current = await firestore.collection('users').doc(profile.uid).get();
      final existing = (current.data()?['documents'] as List<dynamic>? ?? const []).map((e) => e.toString()).toList();
      await firestore.collection('users').doc(profile.uid).update({
        'documents': [...existing, ...urls],
        'verificationStatus': 'pending',
      });
      await session.refresh();
      if (mounted) {
        setState(() {
          _files.clear();
          _progress = 'Documents submitted. An admin will review them.';
        });
      }
    } catch (error) {
      if (mounted) setState(() => _progress = error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = session.profile;
    if (profile == null) return const Center(child: CircularProgressIndicator());
    final approved = profile.verificationStatus == 'approved';
    return Scaffold(
      appBar: AppBar(title: const Text('Landlord verification')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StatusPill(label: profile.verificationStatus, color: approved ? success : warning),
                  const SizedBox(height: 8),
                  Text(approved ? 'You are a verified landlord.' : 'Upload your CNIC and ownership document.',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(
                    approved
                        ? 'Your listings show a verified badge. Keep your documents up to date.'
                        : 'An admin checks the CNIC and ownership paper. This usually takes 1–2 working days. Your documents stay private.',
                    style: const TextStyle(color: muted, fontSize: 12, height: 1.4),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Add documents', style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  const Text('CNIC front and back, plus one ownership document (registry, allotment letter or utility bill).',
                      style: TextStyle(color: muted, fontSize: 12)),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(onPressed: _saving ? null : _pick, icon: const Icon(Icons.upload_file_outlined), label: const Text('Choose photos')),
                  if (_files.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text('${_files.length} document(s) selected', style: const TextStyle(fontSize: 12)),
                    ),
                  if (_progress.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(_progress, style: const TextStyle(color: brown, fontSize: 12)),
                    ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _saving || _files.isEmpty ? null : _submit,
                    child: Text(_saving ? 'Submitting…' : 'Submit for review'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text('Your submitted documents are visible only to you and the admin team.',
              style: TextStyle(color: muted, fontSize: 10), textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
