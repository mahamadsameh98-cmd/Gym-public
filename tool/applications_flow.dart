// The applications flow, run against the Firestore emulator by the app's own
// code: an applicant submits, the admin reads the queue, approves, and the
// applicant sees the decision. Development tool; nothing in lib/ imports it.

// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:gym_reach/data/applications/applications_repository.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/providers/provider_access.dart';
import 'package:gym_reach/data/providers/providers_repository.dart';
import 'package:gym_reach/models/admin_dashboard.dart';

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
    check('Firestore host', true, 'emulator 127.0.0.1:8181');

    final ApplicationsRepository repo = ApplicationsRepository();

    // The applicant.
    final UserCredential member = await FirebaseAuth.instance
        .signInWithEmailAndPassword(
            email: 'member@test.local', password: 'Passw0rd-test');
    check('signed in as the applicant', member.user != null);
    final String id = await repo.submit(
      uid: member.user!.uid,
      email: 'member@test.local',
      kind: ProviderKind.coach,
      name: 'أحمد شعبان',
      area: 'المعادي',
      phone: '01012345678',
      answers: <String, String>{'specialty': 'حديد وتنشيف', 'price': '250'},
    );
    check('the application is a document', id.isNotEmpty, id);

    final ProviderApplication? mine =
        await repo.watchMine(member.user!.uid).first;
    check('the applicant reads his own application',
        mine != null && mine.kind == ProviderKind.coach);
    check('his answers came back', mine != null && mine.answers['specialty'] == 'حديد وتنشيف');

    // The admin.
    await FirebaseAuth.instance.signOut();
    final UserCredential admin = await FirebaseAuth.instance
        .signInWithEmailAndPassword(
            email: 'admin@test.local', password: 'Passw0rd-test');
    check('signed in as the admin', admin.user != null);
    final List<ProviderApplication> queue = await repo
        .watchPending()
        .firstWhere((List<ProviderApplication> rows) =>
            rows.any((ProviderApplication a) => a.id == id))
        .timeout(const Duration(seconds: 20));
    check('the admin sees it in the queue', queue.any((ProviderApplication a) => a.id == id));
    check('the queue row carries the kind', queue.firstWhere((ProviderApplication a) => a.id == id).kind == ProviderKind.coach);

    await repo.decide(id, approve: true);
    final List<ProviderApplication> afterQueue = await repo
        .watchPending()
        .firstWhere((List<ProviderApplication> rows) =>
            !rows.any((ProviderApplication a) => a.id == id))
        .timeout(const Duration(seconds: 20));
    check('approving takes it out of the queue',
        !afterQueue.any((ProviderApplication a) => a.id == id));

    // Back to the applicant: the decision reached him.
    await FirebaseAuth.instance.signOut();
    await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: 'member@test.local', password: 'Passw0rd-test');
    final ProviderApplication? decided =
        await repo.watchMine(member.user!.uid).first;
    check('the applicant still sees his record after the decision',
        decided != null, decided?.name ?? '');

    // The door. The approval wrote the provider and the invite, so the
    // applicant's own account now opens the dashboard of his own kind. This
    // asks the same seam the app's sign-in gate asks, with Firebase up, so the
    // answer is the one the app would get.
    final ProviderAccess access =
        ProviderAccess.forApp(MockApiClient(latency: Duration.zero));
    final ProviderInvite? door = await access.inviteFor('member@test.local');
    check('the approval left the applicant a door to open', door != null);
    check('the door is his own provider',
        door?.providerId == ProviderCollections.providerIdFor(id),
        door?.providerId ?? '');
    check('the door knows his kind', door?.kind == ProviderKind.coach,
        door?.kind.name ?? '');
    check('the door carries his own name', door?.name == 'أحمد شعبان',
        door?.name ?? '');
    check('the dashboard is open for him',
        door != null && await access.accessOpen(door.providerId));

    // Another account: no invite, and no way to read his provider record
    // either, so the door is his alone.
    await FirebaseAuth.instance.signOut();
    await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: 'other@test.local', password: 'Passw0rd-test');
    final ProviderInvite? otherDoor = await access.inviteFor('other@test.local');
    check('another account has no door', otherDoor == null);
    bool otherRefused = false;
    String otherWhy = '';
    try {
      await access.accessOpen(ProviderCollections.providerIdFor(id));
    } on FirebaseException catch (e) {
      otherRefused = e.code == 'permission-denied';
      otherWhy = e.code;
    }
    check('another account may not read his provider record', otherRefused,
        otherWhy);

    // Back to the applicant for the last negative: he cannot approve himself.
    await FirebaseAuth.instance.signOut();
    await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: 'member@test.local', password: 'Passw0rd-test');

    // The negative: he cannot approve himself.
    final String second = await repo.submit(
      uid: member.user!.uid,
      email: 'member@test.local',
      kind: ProviderKind.supplements,
      name: 'شركة',
      area: 'القاهرة',
      phone: '01098765432',
      answers: <String, String>{'registration': '123'},
    );
    bool refused = false;
    String why = '';
    try {
      await repo.decide(second, approve: true);
    } on FirebaseException catch (e) {
      refused = e.code == 'permission-denied';
      why = e.code;
    }
    check('an applicant may not approve his own application', refused, why);
  } catch (e) {
    check('the run threw', false, e.toString());
  }

  try {
    html.window.sessionStorage['applicationsFlowResults'] = lines.join('\n');
  } catch (_) {
    // No storage: the screen still shows the lines.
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
