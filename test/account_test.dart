import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remedia/account_page.dart';
import 'package:remedia/accounts.dart';

class _User extends Fake implements User {
  @override
  String get email => 'player@example.test';
  @override
  List<UserInfo> get providerData => [];
}

class _FakeAuth extends Fake implements FirebaseAuth {
  @override
  User? currentUser;
  String? reset;
  @override
  Future<void> sendPasswordResetEmail({
    required String email,
    ActionCodeSettings? actionCodeSettings,
  }) async {
    reset = email;
  }
}

class _Accounts extends Fake implements Accounts {
  @override
  final _FakeAuth auth = _FakeAuth();
  final sessions = StreamController<User?>.broadcast();
  @override
  Stream<User?> get changes => sessions.stream;
  @override
  Future<void> signOut() async {
    auth.currentUser = null;
    sessions.add(null);
  }

  @override
  Future<void> google() async {
    auth.currentUser = _User();
    sessions.add(auth.currentUser);
  }
}

void main() {
  late _Accounts accounts;
  setUp(() {
    accounts = _Accounts();
  });
  tearDown(() async {
    await accounts.sessions.close();
  });
  Future<void> show(WidgetTester t) async {
    await t.pumpWidget(MaterialApp(home: AccountPage(accounts: accounts)));
    await t.pumpAndSettle();
  }

  testWidgets('Renders restored session and responds to sign-out', (t) async {
    accounts.auth.currentUser = _User();
    await show(t);
    expect(find.text('Signed in'), findsOneWidget);
    await t.tap(find.text('Sign out'));
    await t.pumpAndSettle();
    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.text('Signed in'), findsNothing);
  });
  testWidgets('Validates registration and clears passwords on mode change', (
    t,
  ) async {
    await show(t);
    await t.ensureVisible(find.text('Create account'));
    await t.tap(find.text('Create account'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, 'player@example.test');
    await t.enterText(find.byType(TextField).last, 'abc');
    await t.tap(find.byType(FilledButton));
    await t.pumpAndSettle();
    expect(find.text(authMessage('weak-password')), findsOneWidget);
    await t.ensureVisible(find.text('Back to sign in'));
    await t.tap(find.text('Back to sign in'));
    await t.pumpAndSettle();
    expect(
      t.widget<TextField>(find.byType(TextField).last).controller!.text,
      isEmpty,
    );
  });
  testWidgets('Requests a password reset for the trimmed email', (t) async {
    await show(t);
    await t.tap(find.text('Forgot password?'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), ' player@example.test ');
    await t.tap(find.text('Send reset link'));
    await t.pumpAndSettle();
    expect(accounts.auth.reset, 'player@example.test');
    expect(find.textContaining('If an account exists'), findsOneWidget);
  });
  testWidgets('Provider sign-in updates the account view', (t) async {
    await show(t);
    await t.tap(find.text('Test Google in browser'));
    await t.pumpAndSettle();
    expect(find.text('Signed in'), findsOneWidget);
  });
  test('Invalid credentials do not expose whether an address exists', () {
    expect(authMessage('wrong-password'), authMessage('user-not-found'));
    expect(authMessage('invalid-credential'), authMessage('user-not-found'));
  });
}
