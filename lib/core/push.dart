import 'package:firebase_messaging/firebase_messaging.dart';

import 'package:dmp/core/api.dart';

// Asks for permission to show notifications and tells our server where to send them.
Future<void> initPush() async {
  try {
    final m = FirebaseMessaging.instance;
    await m.requestPermission();
    final token = await m.getToken();
    if (token != null) await Api.registerToken(token);
    m.onTokenRefresh.listen((t) async {
      try {
        await Api.registerToken(t);
      } catch (e) {
        // try again next time
      }
    });
  } catch (e) {
    // Notifications are optional; the app works without them.
  }
}
