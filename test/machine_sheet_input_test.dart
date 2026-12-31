// Typing a machine's name, on the path a keyboard actually uses.
//
// On a real phone the name went into a box that stayed empty: the save button
// never lit and the sheet asked for a name that had already been typed. The
// tests that existed before this one set the field's text directly, which is
// the one path that cannot fail — so they were green while the member was
// stuck. These go through the text input channel, and they check that what was
// typed survives the sheet rebuilding around it.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/member_machine_store.dart';
import 'package:gym_reach/features/progress/gym_equipment_picker_screen.dart';
import 'package:gym_reach/features/progress/machine_sheet.dart';
import 'package:gym_reach/models/exercise_catalog.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 60));
    tester.takeException();
  }
}

Future<void> _open(WidgetTester tester, {ValueChanged<MachineDraft?>? onDone}) async {
  await tester.pumpWidget(TokensScope(
    tokens: const NavyTokens(),
    child: MaterialApp(
      theme: buildAppTheme(const NavyTokens()),
      home: Scaffold(
        body: Builder(
          builder: (BuildContext context) => Center(
            child: TextButton(
              key: const Key('open'),
              onPressed: () async {
                final MachineDraft? draft = await showMachineSheet(
                  context,
                  title: 'جهاز عندك',
                );
                onDone?.call(draft);
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.byKey(const Key('open')));
  await _settle(tester);
}

void main() {
  testWidgets('a typed name reaches the button that saves it',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    MachineDraft? saved;
    await _open(tester, onDone: (MachineDraft? d) => saved = d);

    // The sheet opens with the field focused, so a keyboard is already there.
    expect(tester.testTextInput.hasAnyClients, isTrue,
        reason: 'the name field must be connected to the keyboard when the '
            'sheet opens');

    await tester.enterText(
        find.byKey(const Key('machine-name')), 'جهاز الصدر');
    await _settle(tester);
    // A name without a muscle is still not saveable, and the sheet says why.
    expect(find.byKey(const Key('machine-save-why')), findsOneWidget);

    await tester.tap(find.byKey(const Key('machine-section-chest')));
    await _settle(tester);
    // Toggling a muscle rebuilds the sheet; the name must still be there, and
    // the warning must be gone because both halves are now filled.
    expect(find.text('جهاز الصدر'), findsOneWidget);
    expect(find.byKey(const Key('machine-save-why')), findsNothing);

    await tester.tap(find.byKey(const Key('machine-save')));
    await _settle(tester);
    expect(saved, isNotNull);
    expect(saved!.name, 'جهاز الصدر');
    expect(saved!.groups, <ExerciseGroup>[ExerciseGroup.chest]);
  });

  testWidgets('a name alone is not enough to save', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    MachineDraft? saved;
    await _open(tester, onDone: (MachineDraft? d) => saved = d);

    await tester.enterText(
        find.byKey(const Key('machine-name')), 'جهاز الصدر');
    await _settle(tester);
    await tester.tap(find.byKey(const Key('machine-save')));
    await _settle(tester);
    expect(saved, isNull, reason: 'a machine with no muscle is not browsable');
  });

  testWidgets('a save that fails says so instead of closing over nothing',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: MachinePickerScreen(
          memberId: 'm1',
          catalog: <CatalogExercise>[],
          selected: const <int>{},
          machines: _BrokenStore(),
          onSelect: (int logId) async {},
          pickPhoto: () async => null,
        ),
      ),
    ));
    await _settle(tester);

    await tester.tap(find.byKey(const Key('machine-picker-add-own')));
    await _settle(tester);
    await tester.enterText(
        find.byKey(const Key('machine-name')), 'جهاز الصدر');
    await _settle(tester);
    await tester.tap(find.byKey(const Key('machine-section-chest')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('machine-save')));
    await _settle(tester);

    // The sheet closed, the write threw, and the member is told — not left
    // looking at a screen where nothing happened.
    expect(find.textContaining('الجهاز ما اتحفظش'), findsOneWidget);
  });
}

/// A store whose write fails, for the one path that must not be silent.
class _BrokenStore implements MemberMachineStore {
  @override
  Future<List<MemberMachine>> list(String memberId) async =>
      <MemberMachine>[];

  @override
  Future<List<MemberMachine>> add(
    String memberId, {
    required String name,
    required List<ExerciseGroup> groups,
    LiftLoad load = LiftLoad.stack,
    int? exerciseId,
    String? photoPath,
    DateTime? now,
  }) async {
    throw StateError('the disk said no');
  }

  @override
  Future<List<MemberMachine>> rename(
          String memberId, String id, String name) async =>
      <MemberMachine>[];

  @override
  Future<List<MemberMachine>> setGroups(
          String memberId, String id, List<ExerciseGroup> groups) async =>
      <MemberMachine>[];

  @override
  Future<List<MemberMachine>> setLoad(
          String memberId, String id, LiftLoad load) async =>
      <MemberMachine>[];

  @override
  Future<List<MemberMachine>> setPhoto(
          String memberId, String id, String? path) async =>
      <MemberMachine>[];

  @override
  Future<List<MemberMachine>> remove(String memberId, String id) async =>
      <MemberMachine>[];

  @override
  Future<MemberMachine?> byLogId(String memberId, int logId) async => null;
}
