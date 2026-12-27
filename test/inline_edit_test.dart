// A line edited where it is written.
//
// The provider's page is the editing surface: a pencil beside each element,
// the element turning into a field in place, and a failed save leaving the
// field open with the words still in it. A form on another screen is what this
// replaced, so the tests hold the two properties that made it better: the
// element stays visible while it is edited, and nothing is saved by accident.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:gym_reach/widgets/inline_edit.dart';

Widget _host(Widget child) {
  const AppTokens tokens = NavyTokens();
  return TokensScope(
    tokens: tokens,
    child: MaterialApp(
      theme: buildAppTheme(tokens),
      builder: (BuildContext context, Widget? c) => Directionality(
        textDirection: TextDirection.rtl,
        child: c ?? const SizedBox.shrink(),
      ),
      home: Scaffold(body: Center(child: child)),
    ),
  );
}

void main() {
  testWidgets('a member sees the words and no pencil', (WidgetTester tester) async {
    await tester.pumpWidget(_host(InlineEdit(
      value: 'أحمد شعبان',
      enabled: false,
      pencilKey: const Key('pencil'),
      onSave: (String _) async {},
    )));
    expect(find.text('أحمد شعبان'), findsOneWidget);
    expect(find.byKey(const Key('pencil')), findsNothing);
  });

  testWidgets('the owner taps the pencil and edits in place', (WidgetTester tester) async {
    String? saved;
    await tester.pumpWidget(_host(InlineEdit(
      value: 'أحمد شعبان',
      enabled: true,
      label: 'الاسم',
      pencilKey: const Key('pencil'),
      fieldKey: const Key('field'),
      onSave: (String v) async => saved = v,
    )));

    await tester.tap(find.byKey(const Key('pencil')));
    await tester.pumpAndSettle();

    // The field is on the page, not on another screen, and it holds what the
    // line held.
    expect(find.byKey(const Key('field')), findsOneWidget);
    expect(find.text('أحمد شعبان'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('field')), 'أحمد شعبان حسن');
    await tester.tap(find.byKey(const Key('inline-save')));
    await tester.pumpAndSettle();

    expect(saved, 'أحمد شعبان حسن');
    expect(find.byKey(const Key('field')), findsNothing);
  });

  testWidgets('cancel leaves the old words and saves nothing',
      (WidgetTester tester) async {
    String? saved;
    await tester.pumpWidget(_host(InlineEdit(
      value: 'قديم',
      enabled: true,
      pencilKey: const Key('pencil'),
      fieldKey: const Key('field'),
      onSave: (String v) async => saved = v,
    )));
    await tester.tap(find.byKey(const Key('pencil')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('field')), 'جديد');
    await tester.tap(find.byKey(const Key('inline-cancel')));
    await tester.pumpAndSettle();
    expect(saved, isNull);
    expect(find.text('قديم'), findsOneWidget);
  });

  testWidgets('a save that fails keeps the field open and says so',
      (WidgetTester tester) async {
    await tester.pumpWidget(_host(InlineEdit(
      value: 'قديم',
      enabled: true,
      pencilKey: const Key('pencil'),
      fieldKey: const Key('field'),
      onSave: (String v) async => throw StateError('offline'),
    )));
    await tester.tap(find.byKey(const Key('pencil')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('field')), 'جديد');
    await tester.tap(find.byKey(const Key('inline-save')));
    await tester.pumpAndSettle();

    // The words he typed are still there: a failed save must never look like a
    // successful one that lost his edit.
    expect(find.byKey(const Key('field')), findsOneWidget);
    expect(find.byKey(const Key('inline-error')), findsOneWidget);
  });

  testWidgets('an empty line shows the hint the owner needs to fill it',
      (WidgetTester tester) async {
    await tester.pumpWidget(_host(InlineEdit(
      value: '',
      enabled: true,
      emptyHint: 'اكتب سطر تحت اسمك',
      onSave: (String _) async {},
    )));
    expect(find.text('اكتب سطر تحت اسمك'), findsOneWidget);
  });
}
