import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../providers/session.dart';
import '../../services/auth_service.dart';
import '../../widgets/brand.dart';

class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  bool _sending = false;
  bool _checking = false;
  String _message = '';

  Future<void> _resend() async {
    setState(() => _sending = true);
    try {
      await AuthService().resendVerification();
      setState(() => _message = 'Verification email sent. In the emulator, open the Auth emulator UI to copy the link.');
    } catch (error) {
      setState(() => _message = friendlyAuthError(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _check() async {
    setState(() => _checking = true);
    try {
      await AuthService().reloadUser();
      final verified = AuthService().currentUser?.emailVerified ?? false;
      if (!verified) {
        setState(() => _message = 'Not verified yet. Open the link in your inbox, then try again.');
        return;
      }
      await session.refresh();
      if (!mounted) return;
      context.go(session.homePath);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = AuthService().currentUser?.email ?? 'your email';
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const BrandMark(size: 44),
                  const SizedBox(height: 28),
                  const Icon(Icons.mark_email_unread_outlined, color: crimson, size: 48),
                  const SizedBox(height: 12),
                  const Text('Verify your email', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text('We sent a link to $email. Verify it to create listings, send messages and write reviews.',
                      style: const TextStyle(color: muted, height: 1.4)),
                  const SizedBox(height: 8),
                  const Text('Emulator tip: open http://127.0.0.1:4000/auth and open the verification link shown there.',
                      style: TextStyle(color: muted, fontSize: 11)),
                  if (_message.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(_message, style: const TextStyle(color: brown, fontSize: 12)),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _checking ? null : _check,
                    child: Text(_checking ? 'Checking…' : 'I have verified my email'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: _sending ? null : _resend,
                    child: Text(_sending ? 'Sending…' : 'Resend verification email'),
                  ),
                  TextButton(
                    onPressed: () async {
                      await AuthService().signOut();
                      if (context.mounted) context.go('/login');
                    },
                    child: const Text('Sign out'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
