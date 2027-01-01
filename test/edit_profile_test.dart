import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/auth/auth_service.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/member.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('a name and a phone change on his own record', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount(
      'member@example.com',
      name: 'محمد',
      city: 'القاهرة',
      area: 'التجمع الخامس',
    );
    final Member updated = await api.updateProfile(
      name: '  محمد سامح  ',
      phone: '01000000000',
    );
    expect(updated.name, 'محمد سامح');
    expect(updated.phone, '01000000000');
    final Member back = await api.currentMember();
    expect(back.name, 'محمد سامح');
  });

  test('an empty name is refused', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await expectLater(
      api.updateProfile(name: '   '),
      throwsA(isA<ProfileFailure>()),
    );
  });

  test('a phone that is not a phone is refused', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await expectLater(
      api.updateProfile(phone: '123'),
      throwsA(isA<ProfileFailure>()),
    );
  });

  test('two accounts keep their own names', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('a@example.com', name: 'أحمد');
    await api.updateProfile(name: 'أحمد علي');
    await api.setActiveAccount('b@example.com', name: 'سارة');
    final Member b = await api.currentMember();
    expect(b.name, 'سارة');
    await api.setActiveAccount('a@example.com');
    final Member a = await api.currentMember();
    expect(a.name, 'أحمد علي');
  });

  test('the canonical address is the account key', () async {
    expect(canonicalEmail('  member@example.com '),
        'member@example.com');
  });

  test('moving the address starts a fresh account and closes the old door',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockAuthService auth = MockAuthService(latency: Duration.zero);
    final MockApiClient api = MockApiClient(latency: Duration.zero);

    final Session first = await auth.signUp(
      name: 'محمد',
      email: 'old@example.com',
      password: 'password123',
      city: 'القاهرة',
      area: 'المعادي',
    );
    await api.setActiveAccount(first.email, name: first.name);
    await api.updateProfile(name: 'محمد سامح');
    // Something earned under the old address.
    await api.setMemberArea(city: 'القاهرة', area: 'التجمع الخامس');

    // The screen saves the name first, then moves the address carrying it.
    final Session moved =
        await auth.changeEmail(' New@Example.com ', name: 'محمد سامح');
    expect(moved.email, 'new@example.com');
    expect(moved.name, 'محمد سامح');

    // The old address is no longer a way in.
    await auth.signOut();
    await expectLater(
      auth.signIn(email: 'old@example.com', password: 'password123'),
      throwsA(isA<AuthFailure>()),
    );
    // The new one is, with the password he already had.
    final Session back =
        await auth.signIn(email: 'new@example.com', password: 'password123');
    expect(back.email, 'new@example.com');

    // The new account starts empty; the old record is still on the device.
    await api.setActiveAccount(back.email, name: back.name);
    final Member fresh = await api.currentMember();
    expect(fresh.area, '');
    await api.setActiveAccount('old@example.com');
    final Member kept = await api.currentMember();
    expect(kept.area, 'التجمع الخامس');
  });
}
