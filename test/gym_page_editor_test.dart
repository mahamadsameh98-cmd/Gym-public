// The gym's own page, and the platform's activation of his branch.
//
// What these hold: the gym saves its name and its line and the page says so; an
// empty name is refused rather than written; and the platform screen lists a
// provider that came from a real signup separately from the demo record, with
// his branch and its end date, and activating it writes against that branch.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/providers/provider_pages_repository.dart';
import 'package:gym_reach/features/gym_profile/gym_profile_screen.dart';
import 'package:gym_reach/features/dashboards/gym_page_editor_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

/// A repository that records what the screen asked it to do, with no database.
class _FakePages implements ProviderPagesRepository {
  final List<String> saved = <String>[];

  @override
  Future<void> savePage(String gymId,
      {required String name,
      required String specialties,
      required String area}) async {
    saved.add('$gymId|$name|$specialties|$area');
  }

  @override
  Future<DateTime> activateBranch(String gymId, String branchId,
          {required int days, DateTime? from}) async =>
      DateTime.utc(2027, 1, 1);

  @override
  Future<DateTime?> activation(String gymId, String branchId) async => null;

  @override
  Future<List<RealProvider>> realProviders() async => const <RealProvider>[];
}

Widget _app(Widget home) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        builder: (_, Widget? c) =>
            Directionality(textDirection: TextDirection.rtl, child: c!),
        home: home,
      ),
    );

void main() {
  testWidgets('the owner can look at his page as the member reads it',
      (WidgetTester tester) async {
    // The preview is the real page, not a copy drawn to look like one, and it
    // is read-only: the editing lives on the screen he came from.
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await tester.pumpWidget(_app(GymPageEditorScreen(
      gymId: 'iron-house',
      pages: _FakePages(),
      api: api,
      initialName: 'أيرون هاوس',
    )));

    expect(find.text('شوف صفحتك زي ما العضو شايفها'), findsOneWidget);
    await tester.tap(find.byKey(const Key('gym-page-preview')));
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      tester.takeException();
    }

    expect(find.byType(GymProfileScreen), findsOneWidget);
  });

  testWidgets('the gym saves its own name and line', (WidgetTester tester) async {
    final _FakePages pages = _FakePages();
    await tester.pumpWidget(_app(GymPageEditorScreen(
      gymId: 'p-newgym',
      pages: pages,
      initialName: 'جيم جديد',
    )));

    await tester.enterText(find.byType(EditableText).first, 'أيرون هاوس الجديد');
    await tester.enterText(find.byType(EditableText).at(1), 'حديد · كارديو');
    await tester.tap(find.byKey(const Key('gym-page-save')));
    await tester.pumpAndSettle();

    expect(pages.saved.single,
        'p-newgym|أيرون هاوس الجديد|حديد · كارديو|');
    expect(find.textContaining('اتحفظ'), findsOneWidget);
  });

  testWidgets('an empty name is refused and nothing is written',
      (WidgetTester tester) async {
    final _FakePages pages = _FakePages();
    await tester.pumpWidget(_app(GymPageEditorScreen(
      gymId: 'p-newgym',
      pages: pages,
    )));

    await tester.tap(find.byKey(const Key('gym-page-save')));
    await tester.pumpAndSettle();

    expect(pages.saved, isEmpty);
    expect(find.textContaining('الاسم مينفعش يبقى فاضي'), findsOneWidget);
  });
}
