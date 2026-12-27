// The ads flow on an Android device, against the Firebase emulators.
//
// This is the run that counts: the same SDK, the same platform and the same
// rules the app ships with, with the database held on the CI machine rather
// than in the owner's project. The host it talks to is printed, because an
// emulator run pointed at production would look empty rather than wrong.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/ads/ads_repository.dart';
import 'package:gym_reach/models/ad.dart';
import 'package:integration_test/integration_test.dart';

/// Where the emulators listen, seen from inside the Android emulator: the
/// host machine is 10.0.2.2, never 127.0.0.1.
const String _host = String.fromEnvironment('EMULATOR_HOST', defaultValue: '10.0.2.2');
const int _firestorePort = int.fromEnvironment('FIRESTORE_PORT', defaultValue: 8181);
const int _authPort = int.fromEnvironment('AUTH_PORT', defaultValue: 9199);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('admin writes an ad, the member reads it, pausing removes it',
      (WidgetTester tester) async {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'AIzaSyBK5suGqcr0lQya_haU9VJNjt17wYoAg94',
        appId: '1:522898521555:android:16dac384c03e6f3eac8326',
        messagingSenderId: '522898521555',
        projectId: 'gymreach-app-eg',
        storageBucket: 'gymreach-app-eg.firebasestorage.app',
      ),
    );
    FirebaseFirestore.instance.useFirestoreEmulator(_host, _firestorePort);
    await FirebaseAuth.instance.useAuthEmulator(_host, _authPort);
    // ignore: avoid_print
    print('ADS FLOW host: $_host:$_firestorePort (emulator)');

    final UserCredential admin = await FirebaseAuth.instance
        .signInWithEmailAndPassword(
            email: 'admin@test.local', password: 'Passw0rd-test');
    expect(admin.user, isNotNull);

    final AdsRepository repo = AdsRepository();
    final String id = await repo.create(SponsoredAd(
      id: '',
      gymId: 'iron-house',
      gymName: 'أيرون هاوس',
      headline: 'اختبار على الجهاز',
      offer: 'من شاشة الإدارة',
      target: AdTarget.gym,
      targetRef: 'iron-house',
      startsAt: DateTime.now(),
      endsAt: DateTime.now().add(const Duration(days: 30)),
      active: true,
      placement: AdPlacement.middle,
      rotationSeconds: 4,
      priceNew: 2000,
      priceOld: 2400,
    ));
    expect(id, isNotEmpty);

    final List<SponsoredAd> rows = await repo
        .watchAds()
        .firstWhere((List<SponsoredAd> r) => r.any((SponsoredAd a) => a.id == id))
        .timeout(const Duration(seconds: 30));
    final SponsoredAd mine = rows.firstWhere((SponsoredAd a) => a.id == id);
    expect(mine.placement, AdPlacement.middle);
    expect(mine.priceOld, 2400);
    expect(mine.showTo(now: DateTime.now()), isTrue);

    expect(await repo.recordImpression(adId: id, uid: admin.user!.uid), isTrue);
    expect(await repo.recordImpression(adId: id, uid: admin.user!.uid), isFalse);
    expect(await repo.impressionCount(id), 1);

    await repo.pause(id);
    final List<SponsoredAd> after = await repo
        .watchAds()
        .firstWhere((List<SponsoredAd> r) =>
            r.any((SponsoredAd a) => a.id == id && !a.active))
        .timeout(const Duration(seconds: 30));
    expect(after.firstWhere((SponsoredAd a) => a.id == id).endedEarly, isTrue);

    // A member with no owners record cannot write.
    await FirebaseAuth.instance.signOut();
    await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: 'member@test.local', password: 'Passw0rd-test');
    Object? refusal;
    try {
      await repo.create(SponsoredAd(
        id: '',
        gymId: 'iron-house',
        gymName: 'أيرون هاوس',
        headline: 'مش المفروض تتحفظ',
        offer: 'من حساب عضو',
        target: AdTarget.gym,
        targetRef: 'iron-house',
        startsAt: DateTime.now(),
        endsAt: DateTime.now().add(const Duration(days: 30)),
        active: true,
      ));
    } catch (e) {
      refusal = e;
    }
    expect(refusal, isNotNull);
    expect(refusal, isA<FirebaseException>());
    expect((refusal! as FirebaseException).code, 'permission-denied');
  });
}
