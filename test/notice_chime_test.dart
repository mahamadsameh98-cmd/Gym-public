// A notice that arrives while the app is open makes a short sound; a notice
// that was already in the inbox when the screen opened makes none.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/entitlements/entitlements.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/notifications/notice_inbox_screen.dart';
import 'package:gym_reach/models/app_notice.dart';
import 'package:gym_reach/models/booking.dart';
import 'package:gym_reach/models/member.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a new notice cues once, and opening the bell does not',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final List<String> calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        if (call.method == 'SystemSound.play') {
          calls.add(call.arguments as String);
        }
        return null;
      },
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    // The notice is what this file is about, not who may book: the free period
    // is a calendar window and a test that leans on it passes on the 30th and
    // fails on the 31st. The gate itself is tested in subscription_gate_test.dart.
    api.grant(Grant.premium);
    final Member me = await api.currentMember();
    final NoticeScope scope = NoticeScope(NoticeRole.member, me.id);

    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(const NavyTokens()),
      home: TokensScope(
        tokens: const NavyTokens(),
        child: Scaffold(
          body: NoticeBell(api: api, scope: scope),
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // Opening the inbox is silent, whatever was already in it.
    expect(calls, isEmpty);

    // A real booking writes a notice into this member's inbox and signals it.
    final DateTime now = DateTime.now();
    await api.createBooking(BookingRequest(
      gymId: 'iron-house',
      branchId: 'iron-zamalek',
      planId: 'm',
      startDate: DateTime(now.year, now.month, now.day),
      paymentMethod: PaymentMethod.atGym,
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(calls, <String>['SystemSoundType.alert']);

    // Reading the inbox does not re-cue: the same notice is not new twice.
    await api.markNoticeRead(scope, 'booking:${(await api.bookings(me.id)).first.id}:confirmed');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(calls, <String>['SystemSoundType.alert']);
  });
}
