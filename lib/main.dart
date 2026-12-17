import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'api.dart';
import 'shell.dart';
import 'welcome.dart';

const navy = Color(0xFF1F2A5C);
const marigold = Color(0xFFF2B23A);
const ground = Color(0xFFF7F5EF);
const ink = Color(0xFF1B1D29);
const muted = Color(0xFF565A6E);
const border = Color(0xFFC9C5B8);
const cream = Color(0xFFFCEFD2);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: 'AIzaSyB6iBVBmsBBORW4yx45SUWHnvx-f72Pum8',
      appId: '1:433329594056:android:c39f2de315e524cc2b4ffd',
      messagingSenderId: '433329594056',
      projectId: 'daily-morning-program',
      storageBucket: 'daily-morning-program.firebasestorage.app',
    ),
  );
  runApp(const DmpApp());
}

class DmpApp extends StatelessWidget {
  const DmpApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Daily Morning Program',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: navy, primary: navy, secondary: marigold),
        scaffoldBackgroundColor: ground,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: border)),
        ),
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final u = snap.data;
        if (u == null) return const WelcomeScreen();
        return Bootstrap(key: ValueKey(u.uid));
      },
    );
  }
}

Future<void> signOutEverywhere() async {
  try {
    await GoogleSignIn().signOut();
  } catch (e) {
    // not signed in with Google
  }
  await FirebaseAuth.instance.signOut();
}

// After sign-in: check email verification, load the person from our server, then show the app.
class Bootstrap extends StatefulWidget {
  const Bootstrap({super.key});
  @override
  State<Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<Bootstrap> {
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = Api.session();
  }

  void reload() => setState(() => _future = Api.session());

  bool get needsVerify {
    final u = FirebaseAuth.instance.currentUser!;
    final password = u.providerData.any((p) => p.providerId == 'password');
    return password && !u.emailVerified;
  }

  @override
  Widget build(BuildContext context) {
    if (needsVerify) return VerifyEmailScreen(onVerified: reload);
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snap.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('${snap.error}', textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: reload, child: const Text('Try again')),
                  TextButton(onPressed: signOutEverywhere, child: const Text('Sign out')),
                ]),
              ),
            ),
          );
        }
        final data = snap.data!;
        final user = data['user'] as Map<String, dynamic>;
        bool has(String k) => (user[k] ?? '').toString().isNotEmpty;
        final complete = ['legal_name', 'dob', 'gender', 'occupation', 'country_code', 'mobile', 'city', 'state', 'pincode', 'country'].every(has);
        if (!complete) return ProfileScreen(user: user, first: true, onSaved: reload);
        return Shell(data: data, reload: reload);
      },
    );
  }
}
