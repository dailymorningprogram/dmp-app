import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'package:dmp/core/api.dart';
import 'package:dmp/core/i18n.dart';
import 'package:dmp/core/push.dart';
import 'package:dmp/core/settings.dart';
import 'package:dmp/screens/shell.dart';
import 'package:dmp/screens/welcome.dart';

// Colours come from the chosen theme (see settings.dart), so they are looked up each time.
Color get navy => pal.navy;
Color get marigold => pal.accent;
Color get ground => pal.ground;
Color get surface => pal.surface;
Color get ink => pal.ink;
Color get muted => pal.muted;
Color get border => pal.border;
Color get hairline => pal.hair;
Color get cream => pal.cream;
Color get titleInk => pal.title;

// The latest session from the server (person, roles, programs), shared across screens.
Map<String, dynamic> appData = {};
bool get isSuperAdmin => appData['is_super_admin'] == true;
// Super Admin or Admin: can see and set everything except who the Admins are.
bool get isStaff => appData['is_admin'] == true || isSuperAdmin;
bool get isPreacher => appData['is_preacher'] == true;
List<Map<String, dynamic>> get myPrograms => ((appData['programs'] as List?) ?? const []).cast<Map<String, dynamic>>();
List<Map<String, dynamic>> get managedPrograms =>
    myPrograms.where((p) => p['status'] == 'approved' && p['role'] == 'manager').toList();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadSettings();
  await Firebase.initializeApp(
    options: FirebaseOptions(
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
    return ValueListenableBuilder<Pal>(
      valueListenable: palNotifier,
      builder: (context, p, _) {
        final base = ThemeData(
          useMaterial3: true,
          brightness: p.dark ? Brightness.dark : Brightness.light,
          colorScheme: ColorScheme.fromSeed(
            seedColor: p.navy,
            brightness: p.dark ? Brightness.dark : Brightness.light,
            primary: p.dark ? p.accent : p.navy,
            secondary: p.accent,
            surface: p.ground,
          ),
          scaffoldBackgroundColor: p.ground,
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
            textTheme: GoogleFonts.muktaTextTheme(base.textTheme).apply(bodyColor: p.ink, displayColor: p.ink),
            appBarTheme: AppBarTheme(
              backgroundColor: p.ground,
              elevation: 0,
              scrolledUnderElevation: 0,
              titleTextStyle: GoogleFonts.marcellus(fontSize: 20, color: p.title),
              iconTheme: IconThemeData(color: p.title),
            ),
            inputDecorationTheme: InputDecorationTheme(
              filled: true,
              fillColor: p.surface,
              isDense: true,
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: p.border)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: p.border)),
            ),
            filledButtonTheme: FilledButtonThemeData(
              style: FilledButton.styleFrom(
                backgroundColor: p.navy,
                foregroundColor: Colors.white,
                minimumSize: Size(0, 44),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                textStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
            ),
            outlinedButtonTheme: OutlinedButtonThemeData(
              style: OutlinedButton.styleFrom(
                foregroundColor: p.title,
                minimumSize: Size(0, 44),
                side: BorderSide(color: p.border),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                textStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
            ),
          ),
          home: AuthGate(),
        );
      },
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
          return Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final u = snap.data;
        if (u == null) return WelcomeScreen();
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
          return Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snap.hasError && !snap.hasData) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('${snap.error}', textAlign: TextAlign.center),
                  SizedBox(height: 16),
                  FilledButton(onPressed: reload, child: Text('Try again')),
                  TextButton(onPressed: signOutEverywhere, child: Text('Sign out')),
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
