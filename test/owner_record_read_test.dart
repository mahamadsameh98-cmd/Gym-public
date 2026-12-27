// What a launch reads, and what an admin call obeys.
//
// Two failures lived here and both looked like a working app: the owner lost
// the door on the next launch because read() recomputed the role from an
// address list, and a hand-written session file naming an owner address was
// obeyed all the way down into the data layer. Both are pinned here.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/auth/auth_service.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/auth/session_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/admin_dashboard.dart';
import 'package:gym_reach/data/owner/owner_record.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _code = 'OWNER-CODE-1';

/// Deliberately an address that was never on the old allowlist: a test that
/// used one of those would pass with the bug in place and prove nothing.
const String _ownerAddress = 'owner.claim@gymreach.test';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('an owner claimed with the code still owns it after a relaunch',
      () async {
    final MockAuthService first = MockAuthService(
      latency: Duration.zero,
      store: PrefsSessionStore(),
      bootstrapCode: _code,
    );
    await first.signUp(
      name: 'محمد',
      email: _ownerAddress,
      password: 'gymreach2026',
      city: 'القاهرة',
      area: 'المعادي',
    );
    expect((await first.claimOwner(_code)).isOwner, isTrue);

    // A new launch: new auth service, new store object, same device storage.
    final MockAuthService next = MockAuthService(
      latency: Duration.zero,
      store: PrefsSessionStore(),
      bootstrapCode: _code,
    );
    final Session? session = await next.current();
    expect(session, isNotNull);
    expect(session!.isOwner, isTrue,
        reason: 'the owner record survived, so the launch must read it');
  });

  test('a session file naming an owner address is not an owner', () async {
    // Written by hand, exactly as someone editing the device file would: the
    // address is one of the old allowlist, and no owner record exists.
    SharedPreferences.setMockInitialValues(<String, Object>{
      'gymreach.session.v1': jsonEncode(<String, String>{
        'memberId': 'm-1',
        'email': _ownerAddress,
        'name': 'محمد',
        'demo': '0',
      }),
    });
    final Session? session = await PrefsSessionStore().read();
    expect(session, isNotNull);
    expect(session!.isOwner, isFalse);
    expect(session.isDemoOwner, isFalse);

    final MockAuthService auth = MockAuthService(
      latency: Duration.zero,
      store: PrefsSessionStore(),
    );
    expect((await auth.current())!.isOwner, isFalse);
  });

  test('the admin calls obey the record, not the address in the session',
      () async {
    // A forged session: the API is told an address is active, but no owner
    // record exists on this device.
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount(_ownerAddress, name: 'محمد');
    await expectLater(
      api.setPlatformFees(fixed: 100, percent: 5),
      throwsA(isA<StateError>()),
    );

    // The same address, once the device records it as the owner.
    await PrefsSessionStore();
    await (await _record()).set(_ownerAddress);
    final MockApiClient ownerApi = MockApiClient(latency: Duration.zero);
    await ownerApi.setActiveAccount(_ownerAddress, name: 'محمد');
    final fees = await ownerApi.setPlatformFees(fixed: 100, percent: 5);
    expect(fees.commissionFixed, 100);
  });

  test('an owner record for one account does not make another one owner',
      () async {
    await (await _record()).set(_ownerAddress);
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('someone@example.com', name: 'سارة');
    await expectLater(
      api.setPlatformFees(fixed: 100, percent: 5),
      throwsA(isA<StateError>()),
    );
  });
  test('every admin operation refuses a member, not just the gated few',
      () async {
    // The auditor's finding: eight of them never asked at all, and one of
    // those handed the whole platform snapshot to anyone. Each is checked
    // here by name, so adding a ninth without a gate is a visible omission.
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('member@example.com', name: 'عضو');
    final List<Future<Object?> Function()> adminCalls =
        <Future<Object?> Function()>[
      () => api.adminDashboard(),
      () => api.reviewApplication(applicationId: 'a-1', approve: true),
      () => api.setProviderSuspended(providerId: 'p-iron', suspended: true),
      () => api.inviteProvider(
            name: 'جيم',
            email: 'gym@example.com',
            phone: '01000000000',
            kind: ProviderKind.gym,
            placement: 'الجيمات',
          ),
      () => api.addProviderByPhone('01000000000'),
      () => api.platformEarnings(),
      () => api.searchPlatform('حديد'),
      () => api.suspendCommunityGroup('g-1', true),
      () => api.setPlatformFees(fixed: 10, percent: 5),
      () => api.setFreePeriod(days: 30, openEnded: false),
    ];
    for (final Future<Object?> Function() call in adminCalls) {
      await expectLater(call(), throwsA(isA<StateError>()));
    }

    // And the same calls reach the platform once the device records the owner.
    await (await _record()).set('member@example.com');
    expect(await api.adminDashboard(), isNotNull);
  });
}

Future<OwnerRecord> _record() async => OwnerRecord();
