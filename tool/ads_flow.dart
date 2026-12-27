// The ads flow, run against the Firestore emulator by the app's own code.
//
// This is a development tool. It is not part of the app's runtime and nothing
// in lib/ imports it. It exists so the repository, the rules and the document
// shape can be exercised end to end without touching the owner's project.

// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:gym_reach/data/ads/ads_analytics.dart';
import 'package:gym_reach/data/ads/ads_repository.dart';
import 'package:gym_reach/models/ad.dart';
import 'package:gym_reach/models/ad_performance.dart';

Future<List<String>> _run() async {
  final List<String> lines = <String>[];
  void check(String name, bool ok, [String detail = '']) {
    lines.add('${ok ? 'PASS' : 'FAIL'}  $name${detail.isEmpty ? '' : '  [$detail]'}');
  }

  try {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'AIzaSyBK5suGqcr0lQya_haU9VJNjt17wYoAg94',
        appId: '1:522898521555:web:0000000000000000000000',
        messagingSenderId: '522898521555',
        projectId: 'gymreach-app-eg',
        authDomain: 'gymreach-app-eg.firebaseapp.com',
      ),
    );
    FirebaseFirestore.instance.useFirestoreEmulator('127.0.0.1', 8181);
    await FirebaseAuth.instance.useAuthEmulator('127.0.0.1', 9199);
    // Said out loud, so the proof includes where the data came from: a build
    // pointed at production would look empty rather than wrong.
    check('Firestore host', true, 'emulator 127.0.0.1:8181');

    final UserCredential cred = await FirebaseAuth.instance
        .signInWithEmailAndPassword(
            email: 'admin@test.local', password: 'Passw0rd-test')
        ;
    final String uid = cred.user!.uid;
    check('signed in as the test admin', uid.isNotEmpty, uid.substring(0, 6));

    final AdsRepository repo = AdsRepository();
    final String id = await repo
        .create(SponsoredAd(
          id: '',
          gymId: 'iron-house',
          gymName: 'أيرون هاوس',
          headline: 'اختبار من التطبيق',
          offer: 'من شاشة الإدارة',
          target: AdTarget.gym,
          targetRef: 'iron-house',
          startsAt: DateTime.now(),
          endsAt: DateTime.now().add(const Duration(days: 30)),
          active: true,
          placement: AdPlacement.popup,
          rotationSeconds: 4,
          priceNew: 2000,
          priceOld: 2400,
        ))
        ;
    check('the admin write created a document', id.isNotEmpty, id);

    final List<SponsoredAd> back = await repo
        .watchAds()
        .firstWhere((List<SponsoredAd> rows) =>
            rows.any((SponsoredAd a) => a.id == id))
        ;
    final SponsoredAd mine = back.firstWhere((SponsoredAd a) => a.id == id);
    check('the member read finds it', mine.headline.isNotEmpty, mine.headline);
    check('the placement survived the round trip',
        mine.placement == AdPlacement.popup, mine.placement.name);
    check('both prices survived', mine.priceOld == 2400);

    final bool first = await repo
        .recordImpression(adId: id, uid: uid)
        ;
    check('one impression recorded', first);
    final bool second = await repo
        .recordImpression(adId: id, uid: uid)
        ;
    check('a second impression the same day is refused', !second);
    final int count =
        await repo.impressionCount(id);
    check('the count is one document', count == 1, '$count');

    // A tap is counted the same way, once per member per day.
    final bool tapped = await repo.recordTap(adId: id, uid: uid);
    check('one tap recorded', tapped);
    final bool tappedAgain = await repo.recordTap(adId: id, uid: uid);
    check('a second tap the same day is refused', !tappedAgain);

    // The advertiser's numbers, read back through the same code the screen
    // uses: two counts and the window they cover.
    final SponsoredAd forNumbers = (await repo.watchAds().first)
        .firstWhere((SponsoredAd a) => a.id == id);
    final AdPerformance perf =
        await AdsAnalytics().forAd(forNumbers);
    check('the views read back as one', perf.impressions == 1,
        '${perf.impressions}');
    check('the taps read back as one', perf.taps == 1, '${perf.taps}');
    check('the rate is worked out from the two', perf.ctrPercent == 100,
        '${perf.ctrPercent}');
    check('the window came from the documents', perf.periodLabel.isNotEmpty,
        perf.periodLabel);
    check('the sentence is written', perf.verdict.isNotEmpty, perf.verdict);

    // One view and one tap proves the plumbing, not the arithmetic. The
    // numbers only mean something when several different members produce
    // them, so the rest of this run is other members' accounts writing their
    // own documents, exactly the way the app writes them in the field.
    final DateTime now = DateTime.now();
    final DateTime threeDaysAgo = now.subtract(const Duration(days: 3));
    int made = 0;
    for (int i = 0; i < 10; i++) {
      final UserCredential c = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
              email: 'viewer$i@test.local', password: 'Passw0rd-test');
      final String viewer = c.user!.uid;
      // The write carries whatever token Firestore already has; asking for a
      // fresh one first stops a just-created account writing as the previous
      // one and being refused by the rules for the wrong reason.
      await c.user!.getIdToken(true);
      await repo.recordImpression(
          adId: id, uid: viewer, at: i == 0 ? threeDaysAgo : now);
      if (i >= 1 && i <= 3) {
        await repo.recordTap(adId: id, uid: viewer, at: now);
      }
      made++;
    }
    check('ten other members each counted one view', made == 10, '$made');

    await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: 'admin@test.local', password: 'Passw0rd-test');
    final SponsoredAd thin = (await repo.watchAds().first)
        .firstWhere((SponsoredAd a) => a.id == id);
    final AdPerformance eleven = await AdsAnalytics().forAd(thin);
    check('eleven members is eleven views', eleven.impressions == 11,
        '${eleven.impressions}');
    check('four members tapped', eleven.taps == 4, '${eleven.taps}');
    check('the rate is four out of eleven', eleven.ctrPercent == 36,
        '${eleven.ctrPercent}');
    check('eleven views is still too early to judge', eleven.tooEarly);
    check('the sentence says the number is too small',
        eleven.verdict.contains('مينفعش نحكم'), eleven.verdict);
    check('the period spans the three days the views happened over',
        eleven.periodLabel.contains('—'), eleven.periodLabel);

    // Past the threshold the same screen has to change its mind and talk
    // about the taps. The branch is arithmetic, so the threshold is what
    // moves here, not the number of members: the same eleven views and four
    // taps are read again with the line drawn at five.
    final AdPerformance crossed =
        await AdsAnalytics(tooFewViews: 5).forAd(thin);
    check('the same views, read against a line of five',
        crossed.impressions == 11 && crossed.taps == 4,
        '${crossed.impressions}/${crossed.taps}');
    check('past the line it is no longer too early', !crossed.tooEarly);
    check('the rate did not move with the line', crossed.ctrPercent == 36,
        '${crossed.ctrPercent}');
    check('the sentence now talks about the taps',
        crossed.verdict.contains('داس'), crossed.verdict);

    await repo.pause(id);
    final List<SponsoredAd> after = await repo
        .watchAds()
        .firstWhere((List<SponsoredAd> rows) =>
            rows.any((SponsoredAd a) => a.id == id && !a.active))
        ;
    final SponsoredAd paused = after.firstWhere((SponsoredAd a) => a.id == id);
    check('paused: not active, still recorded',
        !paused.active && paused.endedEarly);
    check('paused: the member home no longer shows it',
        !paused.showTo(now: DateTime.now()));

    // The other half of the rule: an account with no owners record cannot
    // write, and the app must not be able to talk itself into it.
    await FirebaseAuth.instance.signOut();
    await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: 'member@test.local', password: 'Passw0rd-test');
    bool refused = false;
    String why = '';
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
    } on FirebaseException catch (e) {
      refused = e.code == 'permission-denied';
      why = e.code;
    }
    check('a non-admin write is refused by the rules', refused, why);
  } catch (e) {
    check('the run threw', false, e.toString());
  }
  // Left where a driver can read it: Flutter paints to a canvas, so there is
  // no text in the DOM for a driver to scrape.
  try {
    html.window.sessionStorage['adsFlowResults'] = lines.join('\n');
  } catch (_) {
    // No storage (a locked-down browser): the screen still shows the lines.
  }
  // Reported back to the driver as text, so the proof is the run's own words
  // and not a screenshot taken at whatever moment the browser stopped painting.
  for (final String line in lines) {
    try {
      await html.HttpRequest.getString(
          'http://127.0.0.1:8177/log?line=${Uri.encodeComponent(line)}');
    } catch (_) {
      // A run without the driver listening is still a valid run.
    }
  }
  return lines;
}

class FlowScreen extends StatefulWidget {
  const FlowScreen({super.key});
  @override
  State<FlowScreen> createState() => _FlowScreenState();
}

class _FlowScreenState extends State<FlowScreen> {
  late final Future<List<String>> _lines = _run();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: FutureBuilder<List<String>>(
          future: _lines,
          builder: (BuildContext context, AsyncSnapshot<List<String>> snap) {
            final List<String> lines = snap.data ?? const <String>['running...'];
            return ListView(
              padding: const EdgeInsets.all(12),
              children: <Widget>[
                for (final String line in lines)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(line,
                        style: TextStyle(
                            fontSize: 13,
                            fontFamily: 'monospace',
                            color: line.startsWith('PASS')
                                ? const Color(0xFF0A6B3E)
                                : (line.startsWith('FAIL')
                                    ? const Color(0xFF9B1C1C)
                                    : Colors.black54))),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

void main() => runApp(const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: FlowScreen(),
    ));
