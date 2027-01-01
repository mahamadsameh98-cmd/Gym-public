// The super-admin role is the server's, read at sign-in, and it is additive:
// it opens the platform's screens without touching how a device is claimed as
// owner, and an account that does not carry it gets nothing.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/owner/owner_record.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('an account the server names is a super admin, and no other is', () async {
    final MockAuthService auth = MockAuthService(
      latency: Duration.zero,
      owner: OwnerRecord(),
      superAdmins: <String>{'member@example.com'},
    );
    await auth.signUp(
        name: 'محمد',
        email: 'member@example.com',
        password: 'pass-123456',
        city: 'القاهرة',
        area: 'المعادي');
    final session = await auth.current();
    expect(session!.isSuperAdmin, isTrue);
    // Additive, not a device claim: the owner record is still empty.
    expect(await OwnerRecord().read(), isNull);
    expect(session.isPlatformAdmin, isTrue);

    await auth.signOut();
    await auth.signUp(
        name: 'آخر',
        email: 'someone.else@example.com',
        password: 'pass-123456',
        city: 'القاهرة',
        area: 'المعادي');
    final other = await auth.current();
    expect(other!.isSuperAdmin, isFalse);
    expect(other.isPlatformAdmin, isFalse);
  });

  test('the role opens the platform screens without a device claim', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    // Before: nobody owns this device, so the admin figures are refused.
    await expectLater(
      api.adminDashboard(),
      throwsA(isA<StateError>()),
    );
    // The server's role for the signed-in account.
    api.setSuperAdmin(true);
    await api.setActiveAccount('member@example.com');
    // Now the platform's screens open, and the device record is still empty.
    expect(await OwnerRecord().read(), isNull);
    await api.adminDashboard();
  });
}
