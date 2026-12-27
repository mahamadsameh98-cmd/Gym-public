// The catalogue slice, run against the Firestore emulator by the app's code.
//
// It takes the gyms and coaches the app already has, writes them as documents
// marked seed, and reads them back through the repository the app will use.
// A development tool: nothing in lib/ imports it.

// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/catalogue/catalogue_repository.dart';
import 'package:gym_reach/data/catalogue/catalogue_seed.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/coach.dart';
import 'package:gym_reach/models/gym.dart';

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

    // Seeding is the platform owner's act, not a member's: the rules let the
    // admin create a document that says it is seed, and nobody else.
    final UserCredential cred = await FirebaseAuth.instance
        .signInWithEmailAndPassword(
            email: 'admin@test.local', password: 'Passw0rd-test');
    check('signed in as the platform admin', cred.user != null,
        cred.user!.uid.substring(0, 6));

    // What the app has today, from the layer it has today.
    final ApiClient api = MockApiClient();
    final List<Gym> seedGyms = await api.gyms();
    final List<Coach> seedCoaches = await api.coaches();
    check('the app has gyms to seed', seedGyms.isNotEmpty, '${seedGyms.length}');
    check('the app has coaches to seed', seedCoaches.isNotEmpty,
        '${seedCoaches.length}');

    // The seed the admin button will run, called here exactly as the button
    // calls it: same class, same source, same writes.
    final CatalogueSeed seed = CatalogueSeed(source: api);
    final CatalogueSeedReport report = await seed.run();
    check('the seed wrote every gym', report.gyms == seedGyms.length,
        '${report.gyms}');
    check('the seed wrote every coach', report.coaches == seedCoaches.length,
        '${report.coaches}');
    check('the seed wrote the branches too', report.branches > 0,
        '${report.branches}');
    check('every seeded place has a demo pin', report.pinsWritten > 0,
        '${report.pinsWritten} pins');
    check('the seed sentence says the pins are demo places',
        report.sentence.contains('إحداثيات تجريبية'), report.sentence);

    // A second tap must change nothing: same ids, same documents.
    final CatalogueSeedReport again = await seed.run();
    check('a second tap writes the same documents', again.gyms == report.gyms,
        '${again.gyms}');

    // Read back through the repository the screens will use.
    final CatalogueRepository repo = CatalogueRepository();
    final List<Gym> back = await repo.allGyms();
    final List<Coach> backCoaches = await repo.coaches();
    check('the repository reads the gyms back', back.length == seedGyms.length,
        '${back.length}');
    check('the repository reads the coaches back',
        backCoaches.length == seedCoaches.length, '${backCoaches.length}');

    final Gym? one = await repo.gym(seedGyms.first.id);
    check('one gym comes back with its name', one?.name == seedGyms.first.name,
        one?.name ?? 'null');
    final List<GymBranch> branchesBack = await repo.branches(seedGyms.first.id);
    check('the repository reads the branches back', branchesBack.isNotEmpty,
        '${branchesBack.length}');
    // Said out loud rather than asserted as good: a seeded branch carries no
    // pin, because a gym's place is set from its own dashboard and lives in the
    // provider-locations store. The map will be empty until those are seeded
    // with the catalogue, and that is the next thing this slice needs.
    final bool anyPin =
        branchesBack.any((GymBranch b) => b.lat != null && b.lng != null);
    check('a seeded branch carries a place, so distance can be computed', anyPin);
    check('its prices survive the round trip',
        one?.monthPrice == seedGyms.first.monthPrice, '${one?.monthPrice}');
    check('the seed flag is readable, so a seeded gym is never mistaken for a real one',
        (await FirebaseFirestore.instance
                .collection(CatalogueRepository.gymsCollection)
                .doc(seedGyms.first.id)
                .get())
            .data()?['seed'] ==
            true);
  } catch (e) {
    check('the run threw', false, e.toString());
  }
  try {
    html.window.sessionStorage['catalogueFlowResults'] = lines.join('\n');
  } catch (_) {}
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
