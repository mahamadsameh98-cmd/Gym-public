// What the app does with the model's answer, not with the model.
//
// On an emulator, from inside the app, the model answered and the app placed
// zero of fifteen fields: the request worked and the reading of it did not.
// The two ways that happens — an answer wrapped in a fence, an answer with a
// sentence in front of it — are what this file pins down, so the next device
// run fails on a real defect instead of on a format.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/ai_reader.dart';
import 'package:gym_reach/data/inbody/inbody_parser.dart';
import 'package:gym_reach/models/inbody.dart';

void main() {
  test('plain JSON is read field by field', () {
    final InBodyRead read = readAiAnswer('{"weight": 72.4, "bmi": 23.6}');
    expect(read.of(InBodyField.weight), 72.4);
    expect(read.of(InBodyField.bmi), 23.6);
    expect(read.failure, InBodyFailure.none);
  });

  test('JSON inside a fenced block is still JSON', () {
    final InBodyRead read = readAiAnswer(
      '```json\n{"weight": 60.6, "bodyFatMass": 16.83}\n```',
    );
    expect(read.of(InBodyField.weight), 60.6);
    expect(read.of(InBodyField.bodyFatMass), 16.83);
  });

  test('a sentence in front of the JSON does not lose the numbers', () {
    final InBodyRead read =
        readAiAnswer('Here is the sheet: {"weight": 80.1} — done.');
    expect(read.of(InBodyField.weight), 80.1);
  });

  test('an answer with no JSON in it places nothing and says so', () {
    final InBodyRead read =
        readAiAnswer('I cannot read this photograph of a report.');
    expect(read.values, isEmpty);
    expect(read.failure, InBodyFailure.nothingPlaced);
  });

  test('an empty answer is no text seen', () {
    expect(readAiAnswer('   ').failure, InBodyFailure.noTextSeen);
  });

  test('an answer cut off mid-object keeps what was complete', () {
    // What the model actually did on the device: one number written as a
    // three-hundred-digit decimal, the answer cut off, no closing brace.
    final String runaway = '72.4${'0' * 296}';
    final InBodyRead read = readAiAnswer(
      '{"weight": $runaway, "bmi": 23.6',
    );
    expect(read.of(InBodyField.weight), 72.4);
    expect(read.of(InBodyField.bmi), 23.6);
  });

  test('two objects in one answer: the first one is the answer', () {
    final InBodyRead read =
        readAiAnswer('{"weight": 72.4}{"bmi": 23.6}');
    expect(read.of(InBodyField.weight), 72.4);
    expect(read.failure, InBodyFailure.none);
  });

  test('numbers written as text are numbers', () {
    // No response schema: the model answers with quoted values, and they are
    // the same reading. This is the shape a real sheet came back in.
    final InBodyRead read = readAiAnswer(
      '{"weight": "60.6", "skeletalMuscle": "26.4", "bodyFatMass": "16.83",'
      ' "visceralFat": "7", "bmi": 22.4}',
    );
    expect(read.of(InBodyField.weight), 60.6);
    expect(read.of(InBodyField.skeletalMuscle), 26.4);
    expect(read.of(InBodyField.bodyFatMass), 16.83);
    expect(read.of(InBodyField.visceralFat), 7);
    expect(read.of(InBodyField.bmi), 22.4);
    expect(read.values.length, 5);
  });

  test('a value that is not a number is not a reading', () {
    final InBodyRead read = readAiAnswer('{"weight": "about 60", "bmi": ""}');
    expect(read.values, isEmpty);
  });
}
