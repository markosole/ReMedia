import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Firebase owns the session and restores it on process restart.
/// No passwords or provider tokens are written to app preferences.
class Accounts {
  Accounts._(this.auth);
  final FirebaseAuth auth;
  late final Stream<User?> changes = auth.authStateChanges();

  static final Future<Accounts> instance = _connect();

  static Future<Accounts> _connect() async {
    final app = kDebugMode
        ? await Firebase.initializeApp(demoProjectId: 'demo-remedia')
        : await Firebase.initializeApp();
    final auth = FirebaseAuth.instanceFor(app: app);
    if (kDebugMode) {
      await auth.useAuthEmulator(
        '127.0.0.1',
        9099,
        automaticHostMapping: false,
      );
    }
    return Accounts._(auth);
  }

  Future<void> google() async {
    // Firebase owns the browser redirect, validates the response and persists the session.
    final provider = GoogleAuthProvider()
      ..setCustomParameters({'prompt': 'select_account'});
    await auth.signInWithProvider(provider);
  }

  Future<void> signOut() => auth.signOut();
}

String authMessage(String code) => switch (code) {
  'web-context-canceled' || 'web-context-cancelled' => 'Sign-in cancelled.',
  'web-context-already-presented' =>
    'Finish the existing sign-in in your browser.',
  'operation-not-allowed' ||
  'unauthorized-domain' => 'This sign-in method is unavailable.',
  'invalid-email' => 'Enter a valid email address.',
  'weak-password' => 'Choose a stronger password with at least six characters.',
  'email-already-in-use' => 'Try signing in or resetting your password.',
  'invalid-credential' ||
  'invalid-login-credentials' ||
  'user-not-found' ||
  'wrong-password' => 'Check your email and password and try again.',
  'too-many-requests' => 'Too many attempts. Please wait before trying again.',
  'network-request-failed' => 'Check your internet connection and try again.',
  'user-disabled' => 'This account has been disabled.',
  'account-exists-with-different-credential' =>
    'Sign in using your original method.',
  _ => 'Could not complete the request. Please try again.',
};
