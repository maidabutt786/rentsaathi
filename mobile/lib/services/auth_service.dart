import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/validators.dart';
import '../models/user.dart';
import 'firebase_refs.dart';

class AdminOnMobileException implements Exception {
  const AdminOnMobileException();
  @override
  String toString() => 'Admin accounts must use the web admin panel. You have been signed out.';
}

class AuthService {
  Stream<User?> get authStateChanges => auth.authStateChanges();

  User? get currentUser => auth.currentUser;

  Stream<AppUser?> profileStream(String uid) {
    return firestore.collection('users').doc(uid).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      return AppUser.fromMap(snapshot.id, snapshot.data() ?? const {});
    });
  }

  Future<AppUser?> loadProfile(String uid) async {
    final snapshot = await firestore.collection('users').doc(uid).get();
    if (!snapshot.exists) return null;
    return AppUser.fromMap(snapshot.id, snapshot.data() ?? const {});
  }

  Future<void> signUp({
    required String name,
    required String email,
    required String password,
    required String role,
    String phone = '',
  }) async {
    if (role != 'student' && role != 'landlord') {
      throw ArgumentError('Only student and landlord accounts can sign up.');
    }
    final cleanEmail = email.trim().toLowerCase();
    final credential = await auth.createUserWithEmailAndPassword(email: cleanEmail, password: password);
    final user = credential.user!;
    await user.updateDisplayName(name.trim());
    await user.sendEmailVerification();
    await firestore.collection('users').doc(user.uid).set({
      'name': name.trim(),
      'email': cleanEmail,
      'phone': normalizePhone(phone),
      'role': role,
      'verificationStatus': role == 'landlord' ? 'pending' : 'approved',
      'suspended': false,
      'savedSearches': <Map<String, dynamic>>[],
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> signIn(String email, String password) async {
    final credential = await auth.signInWithEmailAndPassword(email: email.trim().toLowerCase(), password: password);
    final user = credential.user;
    if (user == null) return;
    final token = await user.getIdTokenResult(true);
    if (token.claims?['admin'] == true || token.claims?['role'] == 'admin') {
      await auth.signOut();
      throw const AdminOnMobileException();
    }
    final profile = await loadProfile(user.uid);
    if (profile?.suspended == true) {
      await auth.signOut();
      throw Exception('This account is suspended. Contact the RentSaathi team.');
    }
  }

  Future<void> signOut() => auth.signOut();

  Future<void> sendPasswordReset(String email) => auth.sendPasswordResetEmail(email: email.trim().toLowerCase());

  Future<void> resendVerification() async {
    final user = auth.currentUser;
    if (user == null) throw Exception('Sign in again to resend the email.');
    await user.sendEmailVerification();
  }

  Future<void> reloadUser() async {
    await auth.currentUser?.reload();
  }

  Future<void> updateProfile({required String name, String phone = ''}) async {
    final user = auth.currentUser;
    if (user == null) throw Exception('Sign in again.');
    await user.updateDisplayName(name.trim());
    await firestore.collection('users').doc(user.uid).update({
      'name': name.trim(),
      'phone': normalizePhone(phone),
    });
  }
}

String friendlyAuthError(Object error) {
  if (error is AdminOnMobileException) return error.toString();
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'invalid-credential':
      case 'invalid-login-credentials':
      case 'user-not-found':
      case 'wrong-password':
        return 'Email or password is incorrect.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'missing-email':
        return 'Enter your email address.';
      case 'missing-password':
        return 'Enter your password.';
      case 'email-already-in-use':
        return 'An account with this email already exists. Try logging in instead.';
      case 'weak-password':
        return 'Use a stronger password: at least 8 characters with upper case, lower case, a number and a special character.';
      case 'too-many-requests':
        return 'Too many attempts. Wait a few minutes and try again.';
      case 'network-request-failed':
        return 'Network problem. Check your connection and try again.';
      case 'operation-not-allowed':
        return 'Email/password sign-in is not enabled in Firebase yet.';
      case 'user-disabled':
        return 'This account has been disabled. Contact support.';
      case 'requires-recent-login':
        return 'Please log in again to continue.';
      default:
        return error.message ?? 'Something went wrong. Please try again.';
    }
  }
  return error.toString().replaceFirst('Exception: ', '');
}
