/// The Firebase project the app signs in against.
///
/// Written out here from the google-services.json the owner generated for the
/// Android client com.gymreach.gym_reach, rather than from a generated file:
/// the values are the same ones that file carries, and keeping them in one
/// readable place makes it obvious which project a build talks to.
///
/// The api key is the Android client key. It ships inside every APK by design;
/// it identifies the project, it does not authorise anything. Access is decided
/// by Firestore rules and Firebase Auth, never by this key.
class FirebaseOptionsFor {
  static const String projectId = 'gymreach-app-eg';
  static const String projectNumber = '522898521555';
  static const String androidAppId =
      '1:522898521555:android:16dac384c03e6f3eac8326';
  static const String apiKey = 'AIzaSyBK5suGqcr0lQya_haU9VJNjt17wYoAg94';
  static const String storageBucket = 'gymreach-app-eg.firebasestorage.app';
}
