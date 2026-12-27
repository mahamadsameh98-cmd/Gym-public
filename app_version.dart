/// The version the app shows on screen.
///
/// It has to match pubspec.yaml, and a test reads pubspec to prove it: the
/// settings screen printed 2.0.3 while the build was 2.0.5 because the number
/// was typed into the screen and nothing checked it.
const String appVersion = '2.0.24';
