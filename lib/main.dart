import 'package:firebase_core/firebase_core.dart';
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
    // App Check is not switched on here, on purpose.
    //
    // It was, and it is what broke the AI reader: the SDK asks Play Integrity
    // for a token before the request, a phone that cannot answer in time (or a
    // Play Integrity registration that is not finished in the console) turns
    // that into a request that never leaves the device, and the reader fell
    // back to the phone with nothing said. The project does not enforce App
    // Check on AI Logic today — the same request from outside the app answers
    // 200 with no token at all — so activating it buys nothing and costs the
    // one feature that needs the network.
    //
    // When the project does start enforcing it, this comes back as a token
    // that is fetched without blocking the request, not before it.
  }
  // The theme is read before the first frame: no flash of the wrong mode for
  // someone who chose light.
  final ThemeStore store = PrefsThemeStore();
  final bool dark = await store.readDark();
  runApp(GymReachApp(themeStore: store, startDark: dark));
}
