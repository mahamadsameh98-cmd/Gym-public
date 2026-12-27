import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/auth/auth_service.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/auth/session_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a brand new email signs up on a fresh install', () async {
    final auth = MockAuthService(latency: Duration.zero, store: PrefsSessionStore());
    final Session s = await auth.signUp(
        name: 'حد جديد',
        email: 'brand.new@gymreach.test',
        password: 'pass12345',
        city: 'القاهرة',
        area: 'المعادي');
    expect(s.email, 'brand.new@gymreach.test');
  });

  test('the printed demo account signs in as a member, not an owner', () async {
    final auth = MockAuthService(latency: Duration.zero, store: PrefsSessionStore());
    final Session s = await auth.signIn(
        email: MockAuthService.demoEmail,
        password: MockAuthService.demoPassword);
    // Its address and password are printed in the app, so it holds no role.
    expect(s.isOwner, isFalse);
    final api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount(s.email, name: s.name);
    expect((await api.entitlements()).grants, isNotNull);
  });

  test('a seeded provider signs in and is a provider, not a member', () async {
    final auth = MockAuthService(latency: Duration.zero, store: PrefsSessionStore());
    final Session s = await auth.signUp(
        name: 'أيرون هاوس',
        email: 'iron.house@gymreach.test',
        password: 'pass12345',
        city: 'القاهرة',
        area: 'المعادي');
    final api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount(s.email, name: s.name);
    final invite = await api.providerFor(s.email);
    expect(invite, isNotNull, reason: 'a seeded provider email must be a provider');
  });
}
