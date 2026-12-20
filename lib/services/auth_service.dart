import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

import '../models/market_user.dart';

class AuthService {
  AuthService({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;
  Completer<void>? _pendingSessionUpdate;
  String? _verificationAwaitingTokenUid;
  String? _signupUid;
  String? _pendingName;
  String? _deliveryError;

  bool get needsNameRetry =>
      _pendingName != null && _auth.currentUser?.uid == _signupUid;

  String? get verificationDeliveryError =>
      _auth.currentUser?.uid == _signupUid ? _deliveryError : null;

  void _clearSignup() {
    _signupUid = null;
    _pendingName = null;
    _deliveryError = null;
  }

  Stream<MarketUser?> get userChanges => _auth.userChanges().asyncMap((
    _,
  ) async {
    // Wait for signup or verification to finish before opening a new screen.
    await _pendingSessionUpdate?.future;
    final user = _auth.currentUser;
    if (user == null) return null;
    return MarketUser(
      id: user.uid,
      name: user.displayName?.trim().isNotEmpty == true
          ? user.displayName!.trim()
          : 'Campus member',
      email: user.email ?? '',
      emailVerified:
          user.emailVerified &&
          !needsNameRetry &&
          user.uid != _verificationAwaitingTokenUid,
      photoUrl: user.photoURL,
    );
  });

  Future<void> signIn({required String email, required String password}) async {
    _clearSignup();
    await _auth.signInWithEmailAndPassword(
      email: _campusAddress(email),
      password: password,
    );
  }

  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final update = Completer<void>();
    _pendingSessionUpdate = update;
    _clearSignup();
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: _campusAddress(email),
        password: password,
      );
      final user = credential.user;
      if (user == null) throw StateError('Signup returned no user.');
      _signupUid = user.uid;
      // The account already exists. A profile error must not skip verification.
      try {
        await user.updateDisplayName(name.trim());
      } catch (_) {
        _pendingName = name.trim();
      }
      try {
        await user.sendEmailVerification();
      } catch (error) {
        _deliveryError =
            'The verification email could not be sent. ${errorMessage(error)}';
      }
    } finally {
      _pendingSessionUpdate = null;
      update.complete();
    }
  }

  Future<bool> checkVerification() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    _campusAddress(user.email ?? '');
    final update = Completer<void>();
    _pendingSessionUpdate = update;
    try {
      if (needsNameRetry) {
        await user.updateDisplayName(_pendingName!);
        _pendingName = null;
      }
      await user.reload();
      final refreshed = _auth.currentUser;
      if (refreshed == null ||
          refreshed.uid != user.uid ||
          !refreshed.emailVerified) {
        return false;
      }
      // Firestore rules check the verification claim in the ID token.
      _verificationAwaitingTokenUid = refreshed.uid;
      if (await refreshed.getIdToken(true) == null) {
        throw FirebaseAuthException(code: 'token-refresh-failed');
      }
      _verificationAwaitingTokenUid = null;
      _clearSignup();
      return true;
    } finally {
      _pendingSessionUpdate = null;
      update.complete();
    }
  }

  Future<void> resendVerification() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw FirebaseAuthException(code: 'user-not-found');
    }
    _campusAddress(user.email ?? '');
    await user.sendEmailVerification();
    _deliveryError = null;
  }

  Future<void> signOut() async {
    await _auth.signOut();
    _clearSignup();
    _verificationAwaitingTokenUid = null;
  }

  String _campusAddress(String email) {
    final normalized = email.trim().toLowerCase();
    if (!MarketUser.isCampusEmail(normalized)) {
      throw FirebaseAuthException(code: 'campus-email-required');
    }
    return normalized;
  }

  static String errorMessage(Object error) {
    if (error is! FirebaseAuthException) {
      return 'Something went wrong. Please try again.';
    }
    return switch (error.code) {
      'campus-email-required' => 'Use a @sabanciuniv.edu email address.',
      'invalid-email' => 'Enter a valid university email address.',
      'wrong-password' ||
      'invalid-credential' ||
      'user-not-found' => 'The email or password is incorrect.',
      'email-already-in-use' =>
        'This email already has an account. Log in instead.',
      'weak-password' =>
        'Choose a stronger password with at least 6 characters.',
      'network-request-failed' => 'Check your connection and try again.',
      'token-refresh-failed' =>
        'Could not refresh your session. Please try again.',
      'too-many-requests' => 'Too many attempts. Try again in a few minutes.',
      'user-disabled' => 'This account has been disabled.',
      'operation-not-allowed' => 'Email and password login is unavailable.',
      _ => 'Authentication could not be completed. Please try again.',
    };
  }
}
