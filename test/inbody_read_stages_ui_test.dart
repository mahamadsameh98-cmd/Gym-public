import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/inbody/inbody_read_stages.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

Widget _host(Widget child) {
  const AppTokens t = NavyTokens();
  return TokensScope(
    tokens: t,
    child: MaterialApp(
      theme: buildAppTheme(t),
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets('three steps when the first pass is the only one',
      (WidgetTester tester) async {
    await tester.pumpWidget(_host(
      const InBodyReadStages(stage: InBodyReadStage.reading),
    ));
    await tester.pump();
    expect(find.text('بنقرا الكلام اللي على الورقة'), findsOneWidget);
    expect(find.text('بنحط كل رقم في خانته'), findsOneWidget);
    expect(find.text('بنحفظ نص الورقة للمراجعة'), findsOneWidget);
    expect(find.text('بنقرا نسخة أوضح من نفس الورقة'), findsNothing);
  });

  testWidgets('the second pass gets its own row while it runs',
      (WidgetTester tester) async {
    await tester.pumpWidget(_host(
      const InBodyReadStages(stage: InBodyReadStage.secondPass),
    ));
    await tester.pump();
    expect(find.text('بنقرا نسخة أوضح من نفس الورقة'), findsOneWidget);
    // The first step is behind it, the two after it are still ahead.
    expect(find.text('بنحط كل رقم في خانته'), findsOneWidget);
  });

  testWidgets('nothing is drawn when nothing is running',
      (WidgetTester tester) async {
    await tester.pumpWidget(_host(
      const InBodyReadStages(stage: InBodyReadStage.idle),
    ));
    await tester.pump();
    expect(find.text('بنقرا الكلام اللي على الورقة'), findsNothing);
  });
}
