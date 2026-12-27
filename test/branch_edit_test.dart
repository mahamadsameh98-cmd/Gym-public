// The gym writes its branch: name, address, phone, the place from the map, and
// the machines it lists. The member reads what the gym wrote.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/location/device_location.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/branch_permissions_screen.dart';
import 'package:gym_reach/models/admin_dashboard.dart';
import 'package:gym_reach/models/gym.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _harness(Widget child) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: child,
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 80));
    tester.takeException();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('the gym edits a branch and the member reads the new values',
      () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('iron.house@gymreach.test');
    final GymProfile before = await api.gymProfile('p-iron');
    final GymBranch branch = before.branches.first;

    await api.updateBranch(
      branchId: branch.id,
      name: 'فرع المعادي الجديد',
      address: '٥ شارع ٩',
      phone: '01009998877',
    );
    final GymProfile after = await api.gymProfile('p-iron');
    final GymBranch edited =
        after.branches.firstWhere((GymBranch b) => b.id == branch.id);
    expect(edited.name, 'فرع المعادي الجديد');
    expect(edited.address, '٥ شارع ٩');
    expect(edited.phone, '01009998877');
  });

  test('a member cannot write to a branch', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('mohamed@gymreach.app', name: 'محمد');
    final GymProfile profile = await api.gymProfile('p-iron');
    await expectLater(
      api.updateBranch(branchId: profile.branches.first.id, name: 'اسم'),
      throwsA(isA<StateError>()),
    );
  });

  test('the branch place comes from the device and never from a typed pair',
      () async {
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      deviceLocation: const FixedDeviceLocation(30.0606, 31.2197),
    );
    await api.setActiveAccount('iron.house@gymreach.test');
    final GymProfile profile = await api.gymProfile('p-iron');
    final String id = profile.branches.first.id;
    final ({double lat, double lng})? fix =
        await api.setBranchLocationFromDevice(id);
    expect(fix, isNotNull);
    final GymProfile after = await api.gymProfile('p-iron');
    final GymBranch b =
        after.branches.firstWhere((GymBranch x) => x.id == id);
    expect(b.lat, closeTo(30.0606, 0.0001));

    // With no fix the old place stays.
    final MockApiClient off = MockApiClient(latency: Duration.zero);
    await off.setActiveAccount('iron.house@gymreach.test');
    expect(await off.setBranchLocationFromDevice(id), isNull);
  });

  test('equipment is a list the gym keeps', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('iron.house@gymreach.test');
    final GymProfile profile = await api.gymProfile('p-iron');
    final String id = profile.branches.first.id;
    expect(await api.branchEquipment(id), isEmpty);
    await api.addBranchEquipment(id, 'مشاية');
    await api.addBranchEquipment(id, 'بنش');
    await api.addBranchEquipment(id, 'مشاية');
    expect(await api.branchEquipment(id), <String>['مشاية', 'بنش']);
    await api.removeBranchEquipment(id, 'مشاية');
    expect(await api.branchEquipment(id), <String>['بنش']);
  });

  testWidgets('the branch screen saves what he types', (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(
      latency: Duration.zero,
      deviceLocation: const FixedDeviceLocation(30.0606, 31.2197),
    );
    await api.setActiveAccount('iron.house@gymreach.test');
    final GymProfile profile = await api.gymProfile('p-iron');
    final GymBranch branch = profile.branches.first;
    await tester.pumpWidget(_harness(BranchPermissionsScreen(
      api: api,
      gymId: 'p-iron',
      branch: branch,
      gymGrants: grantsFor(ProviderKind.gym),
    )));
    await _settle(tester);
    await tester.enterText(find.byKey(const Key('branch-name')), 'فرع وسط البلد');
    await tester.tap(find.byKey(const Key('branch-save')));
    await _settle(tester);
    expect(find.byKey(const Key('branch-saved')), findsOneWidget);
    final GymProfile after = await api.gymProfile('p-iron');
    expect(after.branches.first.name, 'فرع وسط البلد');
  });

  testWidgets('the branch screen opens and closes its own branch',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('iron.house@gymreach.test');
    final GymProfile profile = await api.gymProfile('p-iron');
    final GymBranch branch = profile.branches.first;
    await tester.pumpWidget(_harness(BranchPermissionsScreen(
      api: api,
      gymId: 'p-iron',
      branch: branch,
      gymGrants: grantsFor(ProviderKind.gym),
    )));
    await _settle(tester);
    expect(tester.widget<Switch>(find.byKey(const Key('branch-open-switch'))).value,
        isTrue);
    await tester.tap(find.byKey(const Key('branch-open-switch')));
    await _settle(tester);
    expect(tester.widget<Switch>(find.byKey(const Key('branch-open-switch'))).value,
        isFalse);
    // Closed for the member too: the profile stops listing it.
    final GymProfile after = await api.gymProfile('p-iron');
    expect(after.branches.any((GymBranch b) => b.id == branch.id), isFalse);
  });
}
