import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/validators.dart';
import '../../services/auth_service.dart';
import 'auth_scaffold.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _loading = false;
  String _error = '';
  String _success = '';

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = '';
      _success = '';
    });
    try {
      await AuthService().sendPasswordReset(_email.text);
      setState(() => _success = 'If an account exists for this email, a reset link is on its way. Check spam too.');
    } catch (error) {
      setState(() => _error = friendlyAuthError(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Reset your password',
      subtitle: 'We will email you a secure link. For privacy we show the same message for every email address.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AuthError(message: _error),
            if (_success.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: const Color(0xFFEAF5EA), borderRadius: BorderRadius.circular(10)),
                child: Text(_success, style: const TextStyle(color: Color(0xFF2E7D32), fontSize: 12)),
              ),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline)),
              validator: validateEmail,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _loading ? null : _submit,
              child: Text(_loading ? 'Sending…' : 'Send reset link'),
            ),
            const SizedBox(height: 10),
            OutlinedButton(onPressed: () => context.go('/login'), child: const Text('Back to sign in')),
          ],
        ),
      ),
    );
  }
}
