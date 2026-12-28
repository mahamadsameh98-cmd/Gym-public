/// The version the app shows on screen.
///
/// It has to match pubspec.yaml, and a test reads pubspec to prove it: the
/// settings screen printed 2.0.3 while the build was 2.0.5 because the number
/// was typed into the screen and nothing checked it.
/// The version this build shows on the account screen.
///
/// It is passed in by the build, read from the same pubspec line the artifact
/// is named from, so the number the member reads is the number of the file he
/// installed. The fallback is for a build made without that define, and it is
/// bumped with every release so a stray build cannot claim an old version.
const String appVersion =
    String.fromEnvironment('APP_VERSION', defaultValue: '2.4.98');
