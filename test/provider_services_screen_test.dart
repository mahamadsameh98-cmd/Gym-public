// What a coach sells: the list he writes once, and the rules that stop a row
// from confusing a member.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/training/coach_services_store.dart';
import 'package:gym_reach/features/dashboards/provider_services_screen.dart';
import 'package:gym_reach/models/coach_session.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: home,
        ),
      ),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('a coach with nothing written is told what belongs here',
      (WidgetTester tester) async {
    final MemoryCoachServicesStore store = MemoryCoachServicesStore();
    await tester.pumpWidget(_app(ProviderServicesScreen(
      providerId: 'c-ahmed',
      store: store,
    )));
    await tester.pumpAndSettle();

    expect(find.text('لسه مفيش خدمات'), findsOneWidget);
    expect(find.byKey(const Key('service-add')), findsOneWidget);
  });

  testWidgets('a price of zero is refused where he typed it',
      (WidgetTester tester) async {
    final MemoryCoachServicesStore store = MemoryCoachServicesStore();
    await tester.pumpWidget(_app(ProviderServicesScreen(
      providerId: 'c-ahmed',
      store: store,
    )));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('service-add')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('service-title')), 'باقة ٨ حصص');
    await tester.enterText(find.byKey(const Key('service-price')), '0');
    await tester.tap(find.byKey(const Key('service-save')));
    await tester.pumpAndSettle();

    // The sheet stays open and says why, rather than saving a row a member
    // would read as free.
    expect(find.byKey(const Key('service-problem')), findsOneWidget);
    expect(find.text('اكتب سعر أكبر من صفر.'), findsOneWidget);
    expect(await store.offers('c-ahmed'), isEmpty);
  });

  testWidgets('a package with no period is refused', (WidgetTester tester) async {
    final MemoryCoachServicesStore store = MemoryCoachServicesStore();
    await tester.pumpWidget(_app(ProviderServicesScreen(
      providerId: 'c-ahmed',
      store: store,
    )));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('service-add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('service-title')), 'باقة');
    await tester.enterText(find.byKey(const Key('service-price')), '1200');
    await tester.tap(find.byKey(const Key('service-kind-pack')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('service-sessions')), '8');
    await tester.tap(find.byKey(const Key('service-save')));
    await tester.pumpAndSettle();

    expect(find.text('الباقة لازم يكون ليها مدة بالأيام.'), findsOneWidget);
    expect(await store.offers('c-ahmed'), isEmpty);
  });

  testWidgets('a service he writes is saved and comes back on the list',
      (WidgetTester tester) async {
    final MemoryCoachServicesStore store = MemoryCoachServicesStore();
    await tester.pumpWidget(_app(ProviderServicesScreen(
      providerId: 'c-ahmed',
      store: store,
    )));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('service-add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('service-title')), 'باقة ٨ حصص');
    await tester.enterText(find.byKey(const Key('service-price')), '1200');
    await tester.tap(find.byKey(const Key('service-kind-pack')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('service-sessions')), '8');
    await tester.enterText(find.byKey(const Key('service-days')), '30');
    await tester.tap(find.byKey(const Key('service-save')));
    await tester.pumpAndSettle();

    final List<CoachSessionOffer> saved = await store.offers('c-ahmed');
    expect(saved, hasLength(1));
    expect(saved.single.title, 'باقة ٨ حصص');
    expect(saved.single.sessions, 8);
    expect(saved.single.price, 1200);
    expect(saved.single.durationDays, 30);

    // And the row is on the screen, with what it works out to per session.
    expect(find.text('باقة ٨ حصص'), findsOneWidget);
    // 1200 for 8 sessions reads as 150 a session, so the coach sees the same
    // number a member will compare against.
    expect(find.textContaining('150'), findsWidgets);
  });

  testWidgets('a service he wrote before is on the list when he opens it',
      (WidgetTester tester) async {
    final MemoryCoachServicesStore store = MemoryCoachServicesStore();
    await store.save('c-ahmed', <CoachSessionOffer>[
      const CoachSessionOffer(
        id: 's1',
        kind: SessionKind.single,
        title: 'حصة فردية',
        sessions: 1,
        price: 350,
      ),
    ]);
    await tester.pumpWidget(_app(ProviderServicesScreen(
      providerId: 'c-ahmed',
      store: store,
    )));
    await tester.pumpAndSettle();

    expect(find.text('حصة فردية'), findsOneWidget);
    expect(find.text('لسه مفيش خدمات'), findsNothing);
  });
}
