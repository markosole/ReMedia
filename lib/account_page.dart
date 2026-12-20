import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'accounts.dart';

class AccountButton extends StatelessWidget {
  const AccountButton({super.key});
  @override
  Widget build(BuildContext context) => FutureBuilder<Accounts>(
    future: Accounts.instance,
    builder: (context, snapshot) {
      final accounts = snapshot.data;
      if (accounts == null) {
        return IconButton(
          tooltip: 'Account',
          icon: const Icon(Icons.person_outline),
          onPressed: snapshot.hasError
              ? () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Account sign-in is unavailable in this build. You can still play links.',
                      ),
                    ),
                  );
                }
              : null,
        );
      }
      return StreamBuilder<User?>(
        stream: accounts.changes,
        initialData: accounts.auth.currentUser,
        builder: (context, session) => IconButton(
          tooltip: session.hasData ? 'Your account' : 'Sign in',
          icon: Icon(
            session.hasData ? Icons.account_circle : Icons.person_outline,
            color: session.hasData
                ? Theme.of(context).colorScheme.primary
                : null,
          ),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => AccountPage(accounts: accounts),
            ),
          ),
        ),
      );
    },
  );
}

enum _Mode { signIn, register, reset }

class AccountPage extends StatefulWidget {
  const AccountPage({super.key, required this.accounts});
  final Accounts accounts;
  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  final email = TextEditingController(), password = TextEditingController();
  _Mode mode = _Mode.signIn;
  String? error, notice;
  bool busy = false, hide = true;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  void change(_Mode next) {
    setState(() {
      mode = next;
      password.clear();
      error = notice = null;
      hide = true;
    });
  }

  Future<void> run(Future<void> Function() task) async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = notice = null;
    });
    try {
      await task();
    } on FirebaseAuthException catch (e) {
      if (mounted) error = authMessage(e.code);
    } catch (_) {
      if (mounted) error = authMessage('unknown');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> submit() => run(() async {
    final address = email.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(address)) {
      error = authMessage('invalid-email');
      return;
    }
    final auth = widget.accounts.auth;
    if (mode == _Mode.reset) {
      try {
        await auth.sendPasswordResetEmail(email: address);
      } on FirebaseAuthException catch (e) {
        if (e.code != 'user-not-found') rethrow;
      }
      if (!mounted) return;
      change(_Mode.signIn);
      notice = 'If an account exists, check your email for a reset link.';
      return;
    }
    if (password.text.isEmpty) {
      error = 'Enter your password.';
      return;
    }
    if (mode == _Mode.register) {
      if (password.text.length < 6) {
        error = authMessage('weak-password');
        return;
      }
      await auth.createUserWithEmailAndPassword(
        email: address,
        password: password.text,
      );
    } else {
      await auth.signInWithEmailAndPassword(
        email: address,
        password: password.text,
      );
    }
    if (!mounted) return;
    TextInput.finishAutofillContext(shouldSave: !kDebugMode);
    password.clear();
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('ReMedia account'),
      backgroundColor: Colors.transparent,
    ),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: StreamBuilder<User?>(
              stream: widget.accounts.changes,
              initialData: widget.accounts.auth.currentUser,
              builder: (context, snapshot) {
                final user = snapshot.data;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (kDebugMode) ...[
                      const Text(
                        'Local test only. Use a test email and password.',
                        style: TextStyle(color: Color(0xff9ecbff)),
                      ),
                      const SizedBox(height: 24),
                    ],
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Image.asset('assets/icon.png', width: 48),
                    ),
                    const SizedBox(height: 24),
                    if (user != null) ...[
                      Text(
                        'Signed in',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 12),
                      SelectableText(
                        user.email ?? user.displayName ?? 'ReMedia account',
                      ),
                      const SizedBox(height: 8),
                      Text(
                        user.providerData.any(
                              (p) => p.providerId == 'google.com',
                            )
                            ? 'Google account'
                            : 'Email and password',
                      ),
                      const SizedBox(height: 28),
                      OutlinedButton(
                        onPressed: busy
                            ? null
                            : () => run(() async {
                                await widget.accounts.signOut();
                                if (mounted) {
                                  email.clear();
                                  change(_Mode.signIn);
                                }
                              }),
                        child: const Text('Sign out'),
                      ),
                    ] else
                      ...form(),
                    if (busy)
                      const Padding(
                        padding: EdgeInsets.all(14),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    if (error != null || notice != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            error ?? notice!,
                            style: TextStyle(
                              color: error == null
                                  ? Theme.of(context).colorScheme.primary
                                  : Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 24),
                    const Text(
                      'Your ReMedia account is separate from your YouTube, Instagram and TikTok accounts.',
                      style: TextStyle(color: Color(0xffa4b2c9), height: 1.45),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
  );

  List<Widget> form() {
    final reset = mode == _Mode.reset, register = mode == _Mode.register;
    final label = reset
        ? 'Send reset link'
        : register
        ? 'Create account'
        : 'Sign in';
    return [
      Text(
        reset ? 'Reset password' : label,
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 24),
      AutofillGroup(
        child: Column(
          children: [
            TextField(
              controller: email,
              enabled: !busy,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              autofillHints: kDebugMode ? null : const [AutofillHints.email],
              decoration: const InputDecoration(
                labelText: 'Email address',
                border: OutlineInputBorder(),
              ),
              textInputAction: reset
                  ? TextInputAction.done
                  : TextInputAction.next,
              onSubmitted: reset ? (_) => submit() : null,
            ),
            if (!reset) ...[
              const SizedBox(height: 16),
              TextField(
                controller: password,
                enabled: !busy,
                obscureText: hide,
                autocorrect: false,
                enableSuggestions: false,
                autofillHints: kDebugMode
                    ? null
                    : [
                        register
                            ? AutofillHints.newPassword
                            : AutofillHints.password,
                      ],
                decoration: InputDecoration(
                  labelText: 'Password',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    tooltip: hide ? 'Show password' : 'Hide password',
                    icon: Icon(
                      hide
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () => setState(() => hide = !hide),
                  ),
                ),
                onSubmitted: (_) => submit(),
              ),
            ],
          ],
        ),
      ),
      if (mode == _Mode.signIn)
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: busy ? null : () => change(_Mode.reset),
            child: const Text('Forgot password?'),
          ),
        ),
      const SizedBox(height: 16),
      FilledButton(onPressed: busy ? null : submit, child: Text(label)),
      if (!reset) ...[
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: busy
              ? null
              : () => run(() async {
                  password.clear();
                  await widget.accounts.google();
                }),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
          ),
          child: Text(
            kDebugMode ? 'Test Google in browser' : 'Continue with Google',
          ),
        ),
      ],
      TextButton(
        onPressed: busy
            ? null
            : () =>
                  change(mode == _Mode.signIn ? _Mode.register : _Mode.signIn),
        child: Text(
          mode == _Mode.signIn ? 'Create account' : 'Back to sign in',
        ),
      ),
    ];
  }
}
