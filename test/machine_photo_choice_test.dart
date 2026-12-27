import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:gym_reach/util/gallery_photo.dart';

void main() {
  testWidgets('picking a machine photo asks camera or gallery first', (
    WidgetTester tester,
  ) async {
    const AppTokens tokens = NavyTokens();
    await tester.pumpWidget(
      TokensScope(
        tokens: tokens,
        child: MaterialApp(
          theme: buildAppTheme(tokens),
          home: Builder(
            builder: (BuildContext context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => pickOnePhotoPath(context),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    // The sheet offers both doors, and neither one is taken for him.
    expect(find.byKey(const Key('photo-from-camera')), findsOneWidget);
    expect(find.byKey(const Key('photo-from-gallery')), findsOneWidget);
    expect(find.text('التقاط صورة'), findsOneWidget);
    expect(find.text('من المعرض'), findsOneWidget);
  });
}
