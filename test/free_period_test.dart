// The platform's free period, and premium switched off in this build.
//
// The rule: a new account, gym or coach or member, opens as a full account for
// the number of days the owner set. No premium label, no payment prompt, and no
// screen that says a feature needs unlocking. Premium stays in the code behind
// one flag.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/demo_flags.dart';
import 'package:gym_reach/data/entitlements/entitlements.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/platform_fee_settings_screen.dart';
import 'package:gym_reach/models/platform_settings.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:gym_reach/widgets/premium_badge.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gym_reach/data/owner/owner_record.dart';

Widget _harness(Widget child) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: child,
      ),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('the owner sets the free period, and only the owner can', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    final PlatformSettings saved = await api.setFreePeriod(days: 30, openEnded: false);
    expect(saved.freeDays, 30);
    expect(saved.freeOpenEnded, isFalse);
    expect(saved.freePeriodSet, isTrue);
    expect((await api.platformSettings()).freeDays, 30);

    await api.setActiveAccount('someone@gymreach.test');
    await expectLater(
      api.setFreePeriod(days: 60, openEnded: false),
      throwsA(isA<StateError>()),
    );
    // The number the owner set is untouched by the refused call.
    expect((await api.platformSettings()).freeDays, 30);
  });

  test('an open-ended period is stored as itself and never ends', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    final PlatformSettings saved =
        await api.setFreePeriod(days: 0, openEnded: true);
    expect(saved.freeOpenEnded, isTrue);
    expect(saved.freePeriodSet, isTrue);
    final DateTime longAgo = DateTime.now().subtract(const Duration(days: 4000));
    expect(saved.coversAt(longAgo, DateTime.now()), isTrue);
    expect(saved.freePeriodEnd(DateTime.now()), isNull);
  });

  test('a period of days covers a new account and ends for an old one', () {
    const PlatformSettings settings = PlatformSettings(freeDays: 30);
    final DateTime now = DateTime.now();
    expect(settings.coversAt(now.subtract(const Duration(days: 3)), now), isTrue);
    expect(settings.coversAt(now.subtract(const Duration(days: 31)), now), isFalse);
    // The seed is 30 days, and zero with no open end is the honest off state.
    expect(const PlatformSettings().freeDays, PlatformSettings.seedFreeDays);
    const PlatformSettings off =
        PlatformSettings(freeDays: 0, freeOpenEnded: false);
    expect(off.freePeriodSet, isFalse);
    expect(off.coversAt(now, now), isFalse);
  });

  test('a new member inside the period holds premium with nothing paid', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    await api.setFreePeriod(days: 30, openEnded: false);

    await api.setActiveAccount('new.member@gymreach.test', name: 'عضو جديد');
    final Entitlements e = await api.entitlements();
    expect(e.grants.contains(Grant.premium), isTrue);
  });

  test('with the free period switched off, a new member gets no grant', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    await api.setFreePeriod(days: 0, openEnded: false);
    await api.setActiveAccount('new.member@gymreach.test', name: 'عضو جديد');
    final Entitlements e = await api.entitlements();
    expect(e.grants.contains(Grant.premium), isFalse);
  });

  test('premium is switched off, so nothing is refused', () {
    expect(premiumGatesOn, isFalse);
    expect(Entitlements.free.allows(Feature.measurements), isTrue);
    expect(Entitlements.free.allows(Feature.chat), isTrue);
    expect(Entitlements.lockedWhenFree, isEmpty);
  });

  testWidgets('the premium label draws nothing in this build',
      (WidgetTester tester) async {
    await tester.pumpWidget(_harness(const PremiumBadge()));
    expect(find.text('المدفوعة'), findsNothing);
  });

  testWidgets('the owner saves the free period from his own settings screen',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    await tester.pumpWidget(_harness(PlatformFeeSettingsScreen(api: api)));
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    await tester.dragUntilVisible(
      find.byKey(const Key('free-period-days')),
      find.byType(ListView).first,
      const Offset(0, -220),
    );
    await tester.pump();
    await tester.enterText(find.byKey(const Key('free-period-days')), '45');
    await tester.pump();
    expect(find.text('45 يوم'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('free-period-save')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('free-period-save')));
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    expect(find.byKey(const Key('free-period-saved')), findsOneWidget);
    expect((await api.platformSettings()).freeDays, 45);
  });
}
