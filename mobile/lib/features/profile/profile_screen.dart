import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../core/validators.dart';
import '../../providers/services.dart';
import '../../providers/session.dart';
import '../../services/auth_service.dart';
import '../../widgets/brand.dart';
import '../../widgets/states.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _sending = false;

  Future<void> _resend() async {
    setState(() => _sending = true);
    try {
      await ref.read(authServiceProvider).resendVerification();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Verification email sent.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyAuthError(error))));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _edit() async {
    final profile = session.profile;
    if (profile == null) return;
    final name = TextEditingController(text: profile.name);
    final phone = TextEditingController(text: profile.phone);
    final formKey = GlobalKey<FormState>();
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit profile'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(controller: name, decoration: const InputDecoration(labelText: 'Full name'), validator: validateFullName),
              const SizedBox(height: 12),
              TextFormField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone (optional)'), validator: validatePhone),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              try {
                await ref.read(authServiceProvider).updateProfile(name: name.text, phone: phone.text);
                await session.refresh();
                if (context.mounted) Navigator.pop(context);
              } catch (error) {
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    name.dispose();
    phone.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = session.profile;
    final user = session.user;
    if (profile == null || user == null) return const Center(child: CircularProgressIndicator());
    final verified = user.emailVerified;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!verified) VerifyEmailBanner(onResend: _resend, sending: _sending),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: const Color(0xFFFBE7EB),
                    child: Text(profile.name.isEmpty ? '?' : profile.name.characters.first.toUpperCase(),
                        style: const TextStyle(fontSize: 24, color: crimson, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(height: 10),
                  Text(profile.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  Text(profile.email, style: const TextStyle(color: muted, fontSize: 12)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    children: [
                      StatusPill(label: profile.role, color: brown),
                      StatusPill(label: verified ? 'Email verified' : 'Email not verified', color: verified ? success : warning),
                      if (profile.isLandlord) StatusPill(label: profile.verificationStatus, color: profile.verificationStatus == 'approved' ? success : warning),
                    ],
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(onPressed: _edit, icon: const Icon(Icons.edit_outlined, size: 16), label: const Text('Edit profile')),
                ],
              ),
            ),
          ),
          if (profile.isLandlord) ...[
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.verified_user_outlined, color: crimson),
                title: const Text('Landlord verification'),
                subtitle: Text(profile.verificationStatus == 'approved' ? 'Your documents are verified.' : 'Upload CNIC and ownership documents for the verified badge.'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/landlord/verification'),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.bookmark_outline),
                  title: const Text('Saved searches'),
                  subtitle: Text('${profile.savedSearches.length} saved'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/saved-searches'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.notifications_none),
                  title: const Text('Notifications'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/notifications'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.logout, color: danger),
              title: const Text('Sign out', style: TextStyle(color: danger)),
              onTap: () async {
                await ref.read(authServiceProvider).signOut();
                if (context.mounted) context.go('/login');
              },
            ),
          ),
          const SizedBox(height: 18),
          const Text('RentSaathi · University of Gujrat · Version 1.0.0', textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 10)),
        ],
      ),
    );
  }
}
