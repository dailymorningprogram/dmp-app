import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'api.dart';
import 'i18n.dart';
import 'push.dart';
import 'settings.dart';
import 'shell.dart';
import 'welcome.dart';

const navy = Color(0xFF1F2A5C);
const marigold = Color(0xFFF2B23A);
const ground = Color(0xFFF7F5EF);
const ink = Color(0xFF1B1D29);
const muted = Color(0xFF565A6E);
const border = Color(0xFFC9C5B8);
const cream = Color(0xFFFCEFD2);

// The latest session from the server (person, roles, programs), shared across screens.
Map<String, dynamic> appData = {};
bool get isSuperAdmin => appData['is_super_admin'] == true;
bool get isPreacher => appData['is_preacher'] == true;
List<Map<String, dynamic>> get myPrograms => ((appData['programs'] as List?) ?? const []).cast<Map<String, dynamic>>();
List<Map<String, dynamic>> get managedPrograms =>
    myPrograms.where((p) => p['status'] == 'approved' && p['role'] == 'manager').toList();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadSettings();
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
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: navy, primary: navy, secondary: marigold, surface: ground),
      scaffoldBackgroundColor: ground,
    );
    return MaterialApp(
      title: 'Daily Morning Program',
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        // Slightly smaller text everywhere, whatever the phone's font setting.
        final mq = MediaQuery.of(context);
        final s = mq.textScaler.scale(10) / 10;
        return ValueListenableBuilder<int>(
          valueListenable: fontStep,
          builder: (context, step, _) => MediaQuery(
            data: mq.copyWith(textScaler: TextScaler.linear((s * 0.9).clamp(0.75, 1.0).toDouble() * fontFactors[step])),
            child: child!,
          ),
        );
      },
      theme: base.copyWith(
        textTheme: GoogleFonts.muktaTextTheme(base.textTheme).apply(bodyColor: ink, displayColor: ink),
        appBarTheme: AppBarTheme(
          backgroundColor: ground,
          elevation: 0,
          scrolledUnderElevation: 0,
          titleTextStyle: GoogleFonts.marcellus(fontSize: 20, color: navy),
          iconTheme: const IconThemeData(color: navy),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: border)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: border)),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: navy,
            minimumSize: const Size(0, 44),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: navy,
            minimumSize: const Size(0, 44),
            side: const BorderSide(color: border),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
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
  bool skipped = false;

  Future<Map<String, dynamic>> _load() async {
    final d = await Api.session();
    appData = d;
    final user = d['user'] as Map<String, dynamic>;
    lang.value = (user['language'] ?? 'en') == 'hi' ? 'hi' : 'en';
    initPush();
    return d;
  }

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  void reload() => setState(() => _future = _load());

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
        if (!snap.hasData && !snap.hasError) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snap.hasError && !snap.hasData) {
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
        if (!complete && !skipped) {
          return ProfileScreen(user: user, first: true, onSaved: reload, onSkip: () => setState(() => skipped = true));
        }
        return Shell(data: data, reload: reload, profileComplete: complete);
      },
    );
  }
}
