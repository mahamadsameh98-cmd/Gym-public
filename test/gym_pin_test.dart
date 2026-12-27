// A gym confirms its own branch pin when it applies, the pin is stored, and it
// survives a restart. A missing pin stays missing rather than being invented.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/admin_dashboard.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gym_reach/data/owner/owner_record.dart';
/// The admin operations ask the owner record. A test that reviews, suspends or
/// invites is the owner doing it, so it records the owner first; the applicant
/// account it switches back to stays an ordinary account.
const String _ownerAddress = 'member@example.com';

Future<void> _asOwner(MockApiClient api) async {
  await OwnerRecord().set(_ownerAddress);
  await api.setActiveAccount(_ownerAddress, name: 'محمد');
}


const String _applicant = 'pinnedgym@example.com';

void main() {
  test('a pin typed on the application is stored and reaches the owner', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount(_applicant, name: 'صاحب جيم');
    await api.applyForGym(
      phone: '01012345678',
      gymName: 'جيم النيل',
      area: 'المعادي',
      note: '',
      lat: 30.0606,
      lng: 31.2197,
    );

    await _asOwner(api);

    final AdminDashboard queue = await api.adminDashboard();
    final ProviderApplication app = queue.applications
        .firstWhere((ProviderApplication a) => a.name == 'جيم النيل');
    expect(app.hasPin, isTrue);
    expect(app.lat, closeTo(30.0606, 1e-9));
    expect(app.lng, closeTo(31.2197, 1e-9));
  });

  test('the pin survives a restart', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount(_applicant, name: 'صاحب جيم');
    await api.applyForGym(
      phone: '01012345678',
        gymName: 'جيم النيل', area: 'المعادي', note: '', lat: 30.0606, lng: 31.2197);

    final MockApiClient reopened = MockApiClient(latency: Duration.zero);
    await reopened.setActiveAccount(_applicant, name: 'صاحب جيم');
    await _asOwner(reopened);
    final AdminDashboard queue = await reopened.adminDashboard();
    final ProviderApplication app = queue.applications
        .firstWhere((ProviderApplication a) => a.name == 'جيم النيل');
    expect(app.hasPin, isTrue);
    expect(app.lat, closeTo(30.0606, 1e-9));
  });

  test('no pin means unlocated, not a guessed position', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('nopin@example.com', name: 'صاحب جيم');
    await api.applyForGym(
      phone: '01012345678',
      gymName: 'جيم بدون نقطة', area: 'الدقي', note: '');

    await _asOwner(api);

    final AdminDashboard queue = await api.adminDashboard();
    final ProviderApplication app = queue.applications
        .firstWhere((ProviderApplication a) => a.name == 'جيم بدون نقطة');
    expect(app.hasPin, isFalse);
    expect(app.lat, isNull);
    expect(app.lng, isNull);
  });
}
