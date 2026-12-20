import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'package:dmp/main.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});
  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  bool agreed = false;
  bool busy = false;

  void msg(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> google() async {
    setState(() => busy = true);
    try {
      final g = GoogleSignIn(
        serverClientId: '433329594056-eqse6lsgog1fcb663pq94fd3s8thtods.apps.googleusercontent.com',
      );
      final acc = await g.signIn();
      if (acc == null) return; // cancelled
      final auth = await acc.authentication;
      final cred = GoogleAuthProvider.credential(idToken: auth.idToken, accessToken: auth.accessToken);
      await FirebaseAuth.instance.signInWithCredential(cred);
    } catch (e) {
      msg('Google sign-in did not work: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: navy,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(28, 56, 28, 24),
          child: Column(children: [
            Icon(Icons.spa_outlined, size: 96, color: marigold),
            SizedBox(height: 20),
            Text('Daily Morning Program',
                textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFFBF8F1), fontSize: 32, height: 1.15)),
            SizedBox(height: 14),
            Text('Hare Krishna! Rise early, hear, chant and grow together.',
                textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFD9DCEC), fontSize: 18, height: 1.5)),
            Spacer(),
            CheckboxListTile(
              value: agreed,
              onChanged: (v) => setState(() => agreed = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              checkColor: ink,
              activeColor: marigold,
              side: BorderSide(color: Color(0xFFBFC4DD)),
              title: Text('I agree to the Privacy Policy, which explains how attendance is recorded.',
                  style: TextStyle(color: Color(0xFFBFC4DD), fontSize: 14)),
            ),
            SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: marigold, foregroundColor: ink, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                onPressed: agreed && !busy ? google : null,
                child: Text(busy ? 'Please wait…' : 'Continue with Google', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              ),
            ),
            SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: BorderSide(color: marigold, width: 1.5), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                onPressed: agreed && !busy
                    ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => EmailScreen()))
                    : null,
                child: Text('Sign up or sign in with email', style: TextStyle(fontSize: 17)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class EmailScreen extends StatefulWidget {
  const EmailScreen({super.key});
  @override
  State<EmailScreen> createState() => _EmailScreenState();
}

class _EmailScreenState extends State<EmailScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool creating = true;
  bool busy = false;

  void msg(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> submit() async {
    setState(() => busy = true);
    try {
      final auth = FirebaseAuth.instance;
      if (creating) {
        final c = await auth.createUserWithEmailAndPassword(email: email.text.trim(), password: password.text);
        await c.user?.sendEmailVerification();
      } else {
        await auth.signInWithEmailAndPassword(email: email.text.trim(), password: password.text);
      }
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } on FirebaseAuthException catch (e) {
      msg(e.message ?? e.code);
    } catch (e) {
      msg('$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> reset() async {
    if (email.text.trim().isEmpty) return msg('Type your email first.');
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email.text.trim());
      msg('Password reset link sent. Please check your email.');
    } on FirebaseAuthException catch (e) {
      msg(e.message ?? e.code);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(creating ? 'Create account' : 'Sign in'), backgroundColor: ground),
      body: ListView(padding: EdgeInsets.all(20), children: [
        TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: InputDecoration(labelText: 'Email')),
        SizedBox(height: 12),
        TextField(controller: password, obscureText: true, decoration: InputDecoration(labelText: 'Password (6 or more characters)')),
        SizedBox(height: 20),
        SizedBox(
          height: 50,
          child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: marigold, foregroundColor: ink),
            onPressed: busy ? null : submit,
            child: Text(creating ? 'Create account' : 'Sign in', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          ),
        ),
        TextButton(onPressed: () => setState(() => creating = !creating), child: Text(creating ? 'I already have an account' : 'Create a new account')),
        if (!creating) TextButton(onPressed: reset, child: Text('Forgot password?')),
        if (creating) Text('We will email you a link to verify your address.', style: TextStyle(color: muted)),
      ]),
    );
  }
}

class VerifyEmailScreen extends StatefulWidget {
  final VoidCallback onVerified;
  const VerifyEmailScreen({super.key, required this.onVerified});
  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  String note = '';

  Future<void> check() async {
    await FirebaseAuth.instance.currentUser?.reload();
    if (FirebaseAuth.instance.currentUser?.emailVerified ?? false) {
      widget.onVerified();
    } else {
      setState(() => note = 'Not verified yet. Please tap the link in your email first.');
    }
  }

  Future<void> resend() async {
    await FirebaseAuth.instance.currentUser?.sendEmailVerification();
    setState(() => note = 'Verification email sent again.');
  }

  @override
  Widget build(BuildContext context) {
    final e = FirebaseAuth.instance.currentUser?.email ?? '';
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.mark_email_unread_outlined, size: 64, color: titleInk),
            SizedBox(height: 16),
            Text('Please verify your email\n$e', textAlign: TextAlign.center, style: TextStyle(fontSize: 20)),
            SizedBox(height: 8),
            Text('Open the link we sent you, then come back and tap the button.', textAlign: TextAlign.center, style: TextStyle(color: muted)),
            SizedBox(height: 20),
            FilledButton(onPressed: check, child: Text('I have verified')),
            TextButton(onPressed: resend, child: Text('Send the email again')),
            TextButton(onPressed: signOutEverywhere, child: Text('Use a different account')),
            if (note.isNotEmpty) Padding(padding: EdgeInsets.only(top: 8), child: Text(note, textAlign: TextAlign.center)),
          ]),
        ),
      ),
    );
  }
}
