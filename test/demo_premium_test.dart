import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/demo_flags.dart';
import 'package:gym_reach/data/entitlements/entitlements.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/owner/owner_record.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The demo Premium switch is a compile-time constant, so a plain `flutter test`
/// run sees the ordinary build: the flag off. The demo build asks for it with
/// `--dart-define=DEMO_PREMIUM=true`, and this file only pins the default.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('an ordinary build does not open Premium for an account with no purchase',
      () async {
    expect(demoOpenPremium, isFalse);
    final api = MockApiClient(latency: Duration.zero);
    // The platform's free period is switched off for this check, so the only
    // thing left that could hand out premium is the demo switch itself.
    // Switching the free period off is the owner's, and the owner is the
    // device record.
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    await api.setFreePeriod(days: 0, openEnded: false);
    await api.setActiveAccount('visitor@example.com', name: 'زائر');
    final Entitlements e = await api.entitlements();
    expect(e.isPremium, isFalse);
    expect(e.grants, isNot(contains(Grant.premium)));
  });

  test('premium is switched off in this build, so no screen refuses', () {
    // The gate is in the code and the flag is off: the demo switch is a
    // separate thing, and neither one leaves a screen locked.
    expect(premiumGatesOn, isFalse);
    expect(Entitlements.free.allows(Feature.measurements), isTrue);
  });
}
