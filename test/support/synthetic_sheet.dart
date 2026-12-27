// The one place a test gets its InBody sheet from: the synthetic fixture.
//
// A real member's report is never a fixture (CONTRIBUTING.md). Every test that
// needs a read, a dump or a picture takes it from here, so the numbers on the
// sheet and the numbers in the read cannot drift apart.

import 'dart:convert';
import 'dart:io';

import 'package:gym_reach/data/inbody/inbody_parser.dart';
import 'package:gym_reach/models/inbody.dart';

const String kSyntheticSheetPng = 'test/fixtures/inbody-synthetic-sheet.png';
const String kSyntheticSheetDump = 'test/fixtures/inbody-synthetic-ocr.json';

List<dynamic> loadSyntheticDump() =>
    jsonDecode(File(kSyntheticSheetDump).readAsStringSync()) as List<dynamic>;

/// The dump grouped into the lines the reader saw, the way the reader does it.
List<TextRow> syntheticRows(List<dynamic> raw) {
  final Map<String, List<Map<String, dynamic>>> byLine =
      <String, List<Map<String, dynamic>>>{};
  for (final dynamic item in raw) {
    final Map<String, dynamic> w = item as Map<String, dynamic>;
    byLine.putIfAbsent('${w['b']}-${w['p']}-${w['l']}',
        () => <Map<String, dynamic>>[]).add(w);
  }
  final List<TextRow> rows = <TextRow>[];
  for (final List<Map<String, dynamic>> words in byLine.values) {
    words.sort((Map<String, dynamic> a, Map<String, dynamic> b) =>
        (a['x'] as num).compareTo(b['x'] as num));
    rows.add(TextRow(<TextWord>[
      for (final Map<String, dynamic> w in words)
        TextWord(
          w['t'] as String,
          TextBox(
            left: (w['x'] as num).toDouble(),
            top: (w['y'] as num).toDouble(),
            right: (w['x'] as num).toDouble() + (w['w'] as num).toDouble(),
            bottom: (w['y'] as num).toDouble() + (w['h'] as num).toDouble(),
          ),
        ),
    ]));
  }
  return rows;
}

/// What the reader makes of the synthetic sheet. A screenshot or a screen test
/// that shows a pre-filled value uses this, so the value is one the sheet
/// carries.
InBodyRead readSyntheticSheet() => parseInBody(syntheticRows(loadSyntheticDump()));

/// Every word on the sheet, so a test can prove a value is really on it.
Set<String> syntheticSheetTokens() => <String>{
      for (final dynamic item in loadSyntheticDump())
        (item as Map<String, dynamic>)['t'] as String,
    };
