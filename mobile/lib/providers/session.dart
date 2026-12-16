import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/user.dart';
import '../services/auth_service.dart';

class SessionController extends ChangeNotifier {
  SessionController(this._auth);

  final AuthService _auth;
  StreamSubscription<User?>? _subscription;
  User? _user;
  AppUser? _profile;
  bool _loading = true;
  String? _error;

  User? get user => _user;
  AppUser? get profile => _profile;
  bool get loading => _loading;
  bool get signedIn => _user != null;
  String? get error => _error;

  String get homePath {
    if (_profile?.isLandlord == true) return '/landlord';
    return '/explore';
  }

  void start() {
    _subscription ??= _auth.authStateChanges.listen(_handleUser);
  }

  Future<void> _handleUser(User? user) async {
    _user = user;
    if (user == null) {
      _profile = null;
      _loading = false;
      notifyListeners();
      return;
    }
    try {
      final token = await user.getIdTokenResult(true);
      if (token.claims?['admin'] == true || token.claims?['role'] == 'admin') {
        await _auth.signOut();
        _user = null;
        _profile = null;
        _error = 'Admin accounts must use the web admin panel. You have been signed out.';
        _loading = false;
        notifyListeners();
        return;
      }
      _profile = await _auth.loadProfile(user.uid);
      _error = null;
    } catch (error) {
      _profile = null;
      _error = error.toString();
    }
    _loading = false;
    notifyListeners();
  }

  Future<void> refresh() async {
    final user = _user;
    if (user == null) return;
    _profile = await _auth.loadProfile(user.uid);
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

final session = SessionController(AuthService());
