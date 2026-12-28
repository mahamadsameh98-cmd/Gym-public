// Renders the progress screen with a goal and two scans, so the order and the
// ring can be looked at.

@Tags(<String>['shots'])
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/goals/goal_engine.dart';
import 'package:gym_reach/data/goals/goal_store.dart';
import 'package:gym_reach/data/inbody/inbody_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/progress/progress_screen.dart';
import 'package:gym_reach/models/inbody.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Key _shotKey = Key('shot');

Future<void> _loadFonts() async {
  final FontLoader montserrat = FontLoader('Montserrat');
  for (final String f in <String>[
    'assets/fonts/Montserrat-Regular.ttf',
    'assets/fonts/Montserrat-SemiBold.ttf',
    'assets/fonts/Montserrat-Bold.ttf',
  ]) {
    montserrat.addFont(rootBundle.load(f));
  }
  await montserrat.load();
  final String flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ?? '/tmp/sdk/flutter';
  final File iconFont = File(
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (iconFont.existsSync()) {
    final FontLoader icons = FontLoader('MaterialIcons');
    icons.addFont(
        Future<ByteData>.value(ByteData.sublistView(iconFont.readAsBytesSync())));
    await icons.load();
  }
  final FontLoader arabic = FontLoader('Noto Sans Arabic');
  for (final String f in <String>[
    'assets/fonts/NotoSansArabic-Regular.ttf',
    'assets/fonts/NotoSansArabic-SemiBold.ttf',
    'assets/fonts/NotoSansArabic-Bold.ttf',
  ]) {
    arabic.addFont(rootBundle.load(f));
  }
  await arabic.load();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('progress with the goal in the ring', (WidgetTester tester) async {
    await tester.runAsync(_loadFonts);
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final ApiClient api = MockApiClient(latency: Duration.zero);
    final String memberId = (await api.currentMember()).id;

    final GoalInputs inputs = GoalInputs(
      weightKg: 86.2,
      heightCm: 175,
      age: 28,
      sex: GoalSex.male,
      activity: GoalActivity.moderate,
      goal: GoalKind.lose,
      targetKg: 80.2,
    );
    final MemoryGoalStore goals = MemoryGoalStore();
    await goals.write(StoredGoal(
      inputs: inputs,
      result: computeGoal(inputs),
      source: 'إجاباتك',
      version: 'v1',
      computedAt: DateTime.now(),
    ));

    final MemoryInBodyStore scans = MemoryInBodyStore();
    await scans.add(InBodyReading(
      id: 'a',
      memberId: memberId,
      at: DateTime.now().subtract(const Duration(days: 30)),
      values: <InBodyField, InBodyValue>{
        InBodyField.weight: const InBodyValue(value: 86.2, raw: '86.2'),
        InBodyField.bodyFatPercent:
            const InBodyValue(value: 24.6, raw: '24.6'),
        InBodyField.skeletalMuscle:
            const InBodyValue(value: 33.5, raw: '33.5'),
      },
    ));
    await scans.add(InBodyReading(
      id: 'b',
      memberId: memberId,
      at: DateTime.now().subtract(const Duration(days: 3)),
      values: <InBodyField, InBodyValue>{
        InBodyField.weight: const InBodyValue(value: 82.4, raw: '82.4'),
        InBodyField.bodyFatPercent:
            const InBodyValue(value: 22.1, raw: '22.1'),
        InBodyField.skeletalMuscle:
            const InBodyValue(value: 34.1, raw: '34.1'),
        InBodyField.inBodyScore: const InBodyValue(value: 74, raw: '74'),
      },
    ));

    await tester.pumpWidget(RepaintBoundary(
      key: _shotKey,
      child: TokensScope(
        tokens: const NavyTokens(),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(const NavyTokens()),
          builder: (BuildContext context, Widget? child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: ProgressScreen(
            api: api,
            goalStore: goals,
            inBodyStore: scans,
          ),
        ),
      ),
    ));

    for (int i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 90));
      tester.takeException();
    }

    final RenderRepaintBoundary boundary =
        tester.renderObject(find.byKey(_shotKey)) as RenderRepaintBoundary;
    final ui.Image image = await boundary.toImage(pixelRatio: 2);
    final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
    final File out = File('/downloads/shots/progress-goal-2x.png');
    out.parent.createSync(recursive: true);
    out.writeAsBytesSync(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('wrote ${out.path} ${image.width}x${image.height}');
  });
}
