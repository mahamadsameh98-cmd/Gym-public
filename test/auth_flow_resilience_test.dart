// The session the server gave him must reach the app.
//
// The bug this pins: on the Firebase build the account was created and then the
// app sat on the sign-in screen. The gate follows a stream, and a stream that
// errors stops: one failed device read was enough to strand a member who was
// already signed in. The gate now falls back to asking the service directly.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/app.dart';
import 'package:gym_reach/app_shell.dart';
import 'package:gym_reach/data/auth/auth_service.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/auth/session_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemoryStore implements SessionStore {
  Session? saved;
  final Map<String, StoredAccount> accounts = <String, StoredAccount>{};

  @override
  Future<Session?> read() async => saved;

  @override
  Future<void> write(Session session) async => saved = session;

  @override
  Future<void> clear() async => saved = null;

  @override
  Future<Map<String, StoredAccount>> readAccounts() async => accounts;

  @override
  Future<void> writeAccount(StoredAccount account) async =>
      accounts[account.email.toLowerCase()] = account;

  @override
  Future<void> removeAccount(String email) async =>
      accounts.remove(email.trim().toLowerCase());
}

/// A service whose session stream is broken, the way it is when one device read
/// throws inside it, and whose first direct read lands before the session is
/// there (a launch race). Only the gate's fallback can recover from that: with
/// the stream dead and the first read empty, nothing else would ever arrive.
class _BrokenStreamAuth extends MockAuthService {
  _BrokenStreamAuth({required super.store});

  int reads = 0;

  @override
  Future<Session?> current() async {
    reads++;
    if (reads == 1) {
      return null;
    }
    return super.current();
  }

  @override
  Stream<Session?> get changes => Stream<Session?>.error(
        StateError('the session stream failed'),
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('a broken session stream does not strand a signed-in member',
      (WidgetTester tester) async {
    final _MemoryStore store = _MemoryStore();
    final MockAuthService signer =
        MockAuthService(latency: Duration.zero, store: store);
    await signer.signUp(
      name: 'محمد',
      email: 'member@example.com',
      password: 'gymreach2026',
      city: 'القاهرة',
      area: 'المعادي',
    );

    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final _BrokenStreamAuth auth = _BrokenStreamAuth(store: store);
    await tester.pumpWidget(GymReachApp(auth: auth));
    for (int i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }

    // Inside the app: the shell is there, the sign-in form is not, and the
    // recovery read actually happened.
    expect(auth.reads, greaterThan(1));
    expect(find.byType(AppShell), findsOneWidget);
    expect(find.text('تسجيل الدخول'), findsNothing);
  });
}
