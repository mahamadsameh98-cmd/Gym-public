import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';

import 'app.dart';
import 'data/demo_flags.dart';
import 'data/firebase/firebase_options.dart';
import 'data/theme_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Only a build that asked for real accounts opens the project. The default
  // build talks to the device's own store and never touches the network.
  if (firebaseAccounts) {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: FirebaseOptionsFor.apiKey,
        appId: FirebaseOptionsFor.androidAppId,
        messagingSenderId: FirebaseOptionsFor.projectNumber,
        projectId: FirebaseOptionsFor.projectId,
        storageBucket: FirebaseOptionsFor.storageBucket,
      ),
    );
    // Firebase enforces App Check on AI Logic for every project, so a request
    // without an attestation token is refused — which is how the AI reader was
    // failing silently. Play Integrity on a phone, the debug provider on a
    // development build. A device that cannot attest is not a device that
    // crashes: the app opens and the reader falls back to the phone.
    try {
      await FirebaseAppCheck.instance.activate(
        androidProvider:
            kDebugMode ? AndroidProvider.debug : AndroidProvider.playIntegrity,
      );
    } catch (e) {
      debugPrint('App Check did not start: $e');
    }
  }
  // The theme is read before the first frame: no flash of the wrong mode for
  // someone who chose light.
  final ThemeStore store = PrefsThemeStore();
  final bool dark = await store.readDark();
  runApp(GymReachApp(themeStore: store, startDark: dark));
}
