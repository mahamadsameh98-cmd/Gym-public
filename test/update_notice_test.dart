import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/update_source.dart';
import 'package:gym_reach/features/update/update_notice.dart';
import 'package:gym_reach/models/app_update.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

class FixedSource implements UpdateSource {
  FixedSource(this.update);
  final AppUpdate? update;
  @override
  Future<AppUpdate?> check() async => update;
}

Future<void> pump(WidgetTester tester, UpdateSource source,
    {Future<bool> Function(Uri)? onOpen}) async {
  await tester.pumpWidget(TokensScope(
    tokens: const NavyTokens(),
    child: MaterialApp(
      theme: buildAppTheme(const NavyTokens()),
      home: Scaffold(
        body: UpdateNotice(source: source, currentCode: 2024, onOpen: onOpen),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  test('a newer build is decided by its version code', () {
    const AppUpdate newer = AppUpdate(
        versionName: '2.0.25',
        versionCode: 2025,
        url: 'https://x',
        fromStore: false);
    expect(newer.isNewerThan(2024), isTrue);
    expect(newer.isNewerThan(2025), isFalse);
    const AppUpdate older = AppUpdate(
        versionName: '2.0.23',
        versionCode: 2023,
        url: 'https://x',
        fromStore: true);
    expect(older.isNewerThan(2024), isFalse);
  });

  testWidgets('no source means no notice at all', (tester) async {
    await pump(tester, const NoUpdateSource());
    expect(find.text('فيه نسخة جديدة'), findsNothing);
  });

  testWidgets(
      'a newer test build offers the download, and taps the source link',
      (tester) async {
    Uri? opened;
    await pump(
      tester,
      FixedSource(const AppUpdate(
          versionName: '2.0.25',
          versionCode: 2025,
          url: 'https://example.com/build.apk',
          fromStore: false)),
      onOpen: (Uri uri) async {
        opened = uri;
        return true;
      },
    );
    expect(find.text('فيه نسخة جديدة'), findsOneWidget);
    expect(find.textContaining('2.0.25'), findsOneWidget);
    expect(find.text('نزّل التحديث'), findsOneWidget);
    await tester.tap(find.text('نزّل التحديث'));
    await tester.pumpAndSettle();
    expect(opened.toString(), 'https://example.com/build.apk');
  });

  testWidgets('a published build opens the store instead', (tester) async {
    await pump(
      tester,
      FixedSource(const AppUpdate(
          versionName: '2.0.26',
          versionCode: 2026,
          url:
              'https://play.google.com/store/apps/details?id=com.gymreach.gym_reach',
          fromStore: true)),
      onOpen: (Uri uri) async => true,
    );
    expect(find.text('افتح جوجل بلاي'), findsOneWidget);
  });

  testWidgets('a link that is not https is refused, not opened',
      (tester) async {
    bool called = false;
    await pump(
      tester,
      FixedSource(const AppUpdate(
          versionName: '2.0.25',
          versionCode: 2025,
          url: 'http://insecure.example/build.apk',
          fromStore: false)),
      onOpen: (Uri uri) async {
        called = true;
        return true;
      },
    );
    await tester.tap(find.text('نزّل التحديث'));
    await tester.pumpAndSettle();
    expect(called, isFalse);
    expect(find.textContaining('مش صالح'), findsOneWidget);
  });
}
