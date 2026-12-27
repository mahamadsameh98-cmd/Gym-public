import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/auth/auth_service.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/referral_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));
  test(
      'stable codes; only one platform point for one canonical referred signup',
      () async {
    final auth = MockAuthService(latency: Duration.zero);
    Future<Session> create(String email, [String code = '']) => auth.signUp(
        name: 'عضو',
        referralCode: code,
        email: email,
        password: 'test-pass-123',
        city: 'القاهرة',
        area: 'المعادي');
    await create('first@example.com');
    await create('second@example.com');
    final store = ReferralStore();
    final first = await store.codeFor('FIRST@example.com');
    final second = await store.codeFor('second@example.com');
    expect(first, isNot(second));
    expect(await ReferralStore().codeFor(' first@example.com '), first);
    expect(ReferralStore.fromLink(ReferralStore.link(first)), first);
    expect(ReferralStore.fromLink(Uri.parse('gymreach://gym?code=$first')),
        isNull);
    expect(await store.pointsFor('first@example.com'), 0);
    await expectLater(create('referred@example.com', 'GR-AAAAAAAA'),
        throwsA(isA<AuthFailure>()));
    await create('referred@example.com', first.toLowerCase());
    await expectLater(
        create(' REFERRED@EXAMPLE.COM ', second), throwsA(isA<AuthFailure>()));
    expect(await store.pointsFor('first@example.com'), 1);
    expect(await store.pointsFor('second@example.com'), 0);
    await create('no-code@example.com');
    await expectLater(
        create('NO-CODE@example.com', first), throwsA(isA<AuthFailure>()));
    expect(await store.pointsFor('first@example.com'), 1);
  });
}
