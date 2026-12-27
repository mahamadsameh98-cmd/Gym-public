import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/training/exercise_library_screen.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

void main() {
  testWidgets('the credits screen carries everything CC BY-SA asks for',
      (WidgetTester tester) async {
    const AppTokens tokens = NavyTokens();
    await tester.pumpWidget(TokensScope(
      tokens: tokens,
      child: MaterialApp(
        theme: buildAppTheme(tokens),
        builder: (BuildContext _, Widget? child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: const ExerciseCreditsScreen(),
      ),
    ));
    await tester.pumpAndSettle();

    // Attribution: who, and whose work it builds on.
    expect(find.textContaining('Bryl Lim'), findsWidgets);
    expect(find.textContaining('Everkinetic'), findsWidgets);
    // The licence, and a link to it.
    expect(find.textContaining('CC BY-SA 4.0'), findsWidgets);
    expect(
        find.textContaining('creativecommons.org/licenses/by-sa/4.0'),
        findsWidgets);
    // Changes indicated, as the licence requires.
    expect(find.textContaining('التغييرات'), findsOneWidget);
    // The English wording is there too, selectable.
    expect(find.byKey(const Key('credits-en')), findsOneWidget);
    expect(find.byKey(const Key('credits-ar')), findsOneWidget);
  });
}
