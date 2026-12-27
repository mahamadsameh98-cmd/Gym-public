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
  }
  // The theme is read before the first frame: no flash of the wrong mode for
  // someone who chose light.
  final ThemeStore store = PrefsThemeStore();
  final bool dark = await store.readDark();
  runApp(GymReachApp(themeStore: store, startDark: dark));
}
