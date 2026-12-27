// Item 18: the platform owner and one gym, a private two-way thread. A gym's
// message raises the owner's notification. Bodies are stored encrypted on the
// device; this is at-rest encryption, not end-to-end.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/dashboards/platform_chat_screen.dart';
import 'package:gym_reach/features/dashboards/provider_detail_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:gym_reach/data/chat_cipher.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/app_notice.dart';
import 'package:gym_reach/models/platform_chat.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gym_reach/data/owner/owner_record.dart';

void main() {
  _ownerThreadList();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('a gym starts the thread and the owner hears about it', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);

    await api.setActiveAccount('iron.house@gymreach.test');
    await api.sendPlatformMessage(
        gymId: 'p-iron', body: 'عايزين نعرف مواعيد تجديد الاشتراك.');

    // The owner's notification carries the message, and opens the thread.
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');
    final List<AppNotice> inbox =
        await api.notices(const NoticeScope(NoticeRole.admin, 'platform'));
    final AppNotice asked = inbox.firstWhere(
        (AppNotice n) => n.id.startsWith('chat:p-iron:'));
    expect(asked.title, 'رسالة من جيم');
    expect(asked.body, contains('مواعيد تجديد'));

    await api.sendPlatformMessage(gymId: 'p-iron', body: 'التجديد يوم 15.');
    final List<PlatformChatMessage> thread = await api.platformThread('p-iron');
    expect(thread.length, 2);
    expect(thread.first.side, ChatSide.gym);
    expect(thread.last.side, ChatSide.owner);
    expect(thread.last.body, 'التجديد يوم 15.');

    // The gym reads the same thread from its side.
    await api.setActiveAccount('iron.house@gymreach.test');
    final List<PlatformChatMessage> gymView =
        await api.platformThread('p-iron');
    expect(gymView.length, 2);
    expect(gymView.last.body, 'التجديد يوم 15.');
  });

  test('nobody else can read or write that thread', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('iron.house@gymreach.test');
    await api.sendPlatformMessage(gymId: 'p-iron', body: 'مرحبا');

    // Another gym's account is refused, and so is a member.
    await api.setActiveAccount('elite@gymreach.test');
    await expectLater(api.platformThread('p-iron'), throwsA(isA<StateError>()));
    await expectLater(
      api.sendPlatformMessage(gymId: 'p-iron', body: 'أنا مش الجيم ده'),
      throwsA(isA<StateError>()),
    );
    await api.setActiveAccount('member@example.com');
    await expectLater(api.platformThread('p-iron'), throwsA(isA<StateError>()));
  });

  test('the body is not stored as plain text on the device', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('iron.house@gymreach.test');
    await api.sendPlatformMessage(
        gymId: 'p-iron', body: 'الرقم السري للخزنة 4729');

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String raw = prefs.getString('gymreach.platform.chat.v1') ?? '';
    expect(raw.contains('4729'), isFalse);
    expect(raw.contains('v1:'), isTrue);

    // And the cipher round-trips, so the reader still sees the words.
    final LocalChatCipher cipher = LocalChatCipher('k');
    final String stored = cipher.encrypt('الرقم السري للخزنة 4729');
    expect(stored.contains('4729'), isFalse);
    expect(cipher.decrypt(stored), 'الرقم السري للخزنة 4729');
  });
}

// The owner's side: a row per gym on the admin dashboard, and the thread it
// opens.
void _ownerThreadList() {
  testWidgets('the owner reaches a gym thread from the dashboard',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('iron.house@gymreach.test');
    await api.sendPlatformMessage(gymId: 'p-iron', body: 'محتاجين رد');
    await OwnerRecord().set('member@example.com');
    await api.setActiveAccount('member@example.com');

    tester.view.physicalSize = const Size(430, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: ProviderDetailScreen(api: api, providerId: 'p-iron'),
      ),
    ));
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 120));
      tester.takeException();
    }
    await tester.ensureVisible(find.byKey(const Key('owner-open-gym-chat')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('owner-open-gym-chat')));
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 120));
      tester.takeException();
    }
    expect(find.byType(PlatformChatScreen), findsOneWidget);
    expect(find.text('محتاجين رد'), findsOneWidget);
  });
}
