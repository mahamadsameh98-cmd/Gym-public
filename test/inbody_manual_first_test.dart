import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/inbody_parser.dart';
import 'package:gym_reach/data/inbody/inbody_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/inbody/inbody_confirm_screen.dart';
import 'package:gym_reach/models/inbody.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The confirm screen is manual first: every field is on it whether the reader
/// filled it or not, the ones it read are marked, and the ones it did not are
/// empty and ready to type. These three states are the whole contract.
Widget _app(InBodyRead read, Uint8List? photo) => TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: InBodyConfirmScreen(
          api: MockApiClient(
              latency: Duration.zero, inBodyStore: MemoryInBodyStore()),
          memberId: 'GR-1',
          read: read,
          photoBytes: photo,
        ),
      ),
    );

/// A real 1x1 PNG: the screen decodes whatever it is given, so a fake byte
/// array fails the test for the wrong reason.
Uint8List _photo() => base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=');

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('nothing read: every field present, all empty, none marked',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(
        const InBodyRead(values: <InBodyField, InBodyValue>{}), null));
    await tester.pump();

    for (final InBodyField f in InBodyField.values) {
      expect(find.byKey(Key('inbody-field-${f.name}')), findsOneWidget,
          reason: '${f.name} must be on the form even with nothing read');
      expect(find.byKey(Key('inbody-read-${f.name}')), findsNothing);
    }
    expect(find.byKey(const Key('inbody-read-count')), findsOneWidget);
  });

  testWidgets('partly read: read ones marked, the rest empty',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(
      InBodyRead(
        values: <InBodyField, InBodyValue>{
          InBodyField.weight: const InBodyValue(value: 73.4),
          InBodyField.skeletalMuscle: const InBodyValue(value: 31.2),
        },
      ),
      _photo(),
    ));
    await tester.pump();

    expect(find.byKey(const Key('inbody-read-weight')), findsOneWidget);
    expect(find.byKey(const Key('inbody-read-skeletalMuscle')), findsOneWidget);
    expect(find.byKey(const Key('inbody-read-bodyFat')), findsNothing);
    expect(find.textContaining('قرينا 2 من ${InBodyField.values.length}'),
        findsOneWidget);
  });

  testWidgets('fully read: every field marked, count says all',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(
      InBodyRead(
        values: <InBodyField, InBodyValue>{
          for (final InBodyField f in InBodyField.values)
            f: const InBodyValue(value: 1),
        },
      ),
      _photo(),
    ));
    await tester.pump();

    for (final InBodyField f in InBodyField.values) {
      expect(find.byKey(Key('inbody-read-${f.name}')), findsOneWidget);
    }
    final int n = InBodyField.values.length;
    expect(find.textContaining('قرينا $n من $n'), findsOneWidget);
  });
}
