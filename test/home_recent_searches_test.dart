// The searches he made before, offered back while the box is empty.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/auth/auth_scope.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/payment/payment_service.dart';
import 'package:gym_reach/data/profile_photo.dart';
import 'package:gym_reach/data/recent_searches_store.dart';
import 'package:gym_reach/data/sync/mock_sync_engine.dart';
import 'package:gym_reach/data/sync/sync_scope.dart';
import 'package:gym_reach/features/home/customer_home_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('the list keeps the newest first, once each, and stays short', () async {
    final MemoryRecentSearchesStore store = MemoryRecentSearchesStore();
    await store.remember('جيم');
    await store.remember('حديد');
    await store.remember('جيم');
    expect(await store.terms(), <String>['جيم', 'حديد']);

    for (int i = 0; i < 10; i++) {
      await store.remember('term$i');
    }
    final List<String> terms = await store.terms();
    expect(terms.length, PrefsRecentSearchesStore.limit);
    expect(terms.first, 'term9');
  });

  test('an empty search is not remembered', () async {
    final MemoryRecentSearchesStore store = MemoryRecentSearchesStore();
    await store.remember('   ');
    expect(await store.terms(), isEmpty);
  });

  testWidgets('what he searched for comes back when the box is empty',
      (WidgetTester tester) async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final MockAuthService auth = MockAuthService(latency: Duration.zero);
    await auth.signUp(
      email: 'member@example.com',
      password: 'Correct-Horse-9',
      name: 'عضو',
      area: 'المعادي',
      city: 'القاهرة',
    );
    final MemoryRecentSearchesStore searches = MemoryRecentSearchesStore();
    await searches.remember('جيم ٢٤');

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2;
    await tester.pumpWidget(AuthScope(
      auth: auth,
      child: PaymentScope(
        payments: MockPaymentService(latency: Duration.zero),
        child: SyncScope(
          engine: MockSyncEngine(latency: Duration.zero),
          child: TokensScope(
            tokens: const NavyTokens(),
            child: PhotoScope(
              photo: ProfilePhoto(api),
              child: MaterialApp(
                theme: buildAppTheme(const NavyTokens()),
                builder: (BuildContext context, Widget? child) =>
                    Directionality(
                  textDirection: TextDirection.rtl,
                  child: child ?? const SizedBox.shrink(),
                ),
                home: CustomerHomeScreen(
                  api: api,
                  onOpenGym: (String _) {},
                  onOpenCoach: (String _) {},
                  onOpenAccount: () {},
                  recentSearches: searches,
                ),
              ),
            ),
          ),
        ),
      ),
    ));
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 80));
      tester.takeException();
    }

    // The ad popup is a modal sheet over the header: closed before touching it.
    final Finder close = find.byKey(const Key('ad-popup-close'));
    if (close.evaluate().isNotEmpty) {
      await tester.tap(close);
      for (int i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 80));
        tester.takeException();
      }
    }

    // Nothing shown until the box has his attention.
    expect(find.text('آخر ما دورت عليه'), findsNothing);

    await tester.tap(find.byType(TextField).first);
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 80));
      tester.takeException();
    }

    expect(find.text('آخر ما دورت عليه'), findsOneWidget);
    expect(find.byKey(const Key('recent-search-جيم ٢٤')), findsOneWidget);

    // Tapping one runs it again.
    await tester.tap(find.byKey(const Key('recent-search-جيم ٢٤')));
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 80));
      tester.takeException();
    }
    final TextField field =
        tester.widget<TextField>(find.byType(TextField).first);
    expect(field.controller!.text, 'جيم ٢٤');
  });
}
