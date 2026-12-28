// The AI reader, held to the two rules it exists under: it fills only what the
// phone missed, and a number the phone placed is never overwritten.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/ai_reader.dart';
import 'package:gym_reach/data/inbody/inbody_parser.dart';
import 'package:gym_reach/models/inbody.dart';

void main() {
  const InBodyRead phoneRead = InBodyRead(
    values: <InBodyField, InBodyValue>{
      InBodyField.weight: InBodyValue(value: 82.4, raw: '82.4'),
    },
    suspects: <InBodyField, String>{InBodyField.bmi: 'BMI 24.1'},
    text: 'WEIGHT 82.4',
  );

  test('the model answer becomes the fields the parser knows', () {
    final InBodyRead read = readAiAnswer(
        '{"weight": 81.0, "bodyFatPercent": 21.5, "bmr": 1750}');
    expect(read.failure, InBodyFailure.none);
    expect(read.values[InBodyField.weight]?.value, 81.0);
    expect(read.values[InBodyField.bodyFatPercent]?.value, 21.5);
    expect(read.values[InBodyField.bmr]?.value, 1750);
    // A model's number is one to look at, not one to trust quietly.
    expect(read.values[InBodyField.weight]!.confidence,
        lessThan(InBodyValue.shakyAt));
  });

  test('a missing number is a missing key, not a zero', () {
    final InBodyRead read = readAiAnswer('{"weight": 81.0}');
    expect(read.values.containsKey(InBodyField.bodyFatPercent), isFalse);
    expect(read.values[InBodyField.weight]?.value, 81.0);
  });

  test('nonsense and emptiness are failures, not silent zeros', () {
    expect(readAiAnswer('').failure, InBodyFailure.noTextSeen);
    expect(readAiAnswer('not json').failure, InBodyFailure.nothingPlaced);
    expect(readAiAnswer('{"weight": 0}').failure, InBodyFailure.nothingPlaced);
  });

  test('the merge fills what was missed and never overwrites the phone', () {
    final InBodyRead ai = readAiAnswer(
        '{"weight": 81.0, "bodyFatPercent": 21.5, "bmi": 24.0, "bmr": 1750}');
    final InBodyRead merged = mergeMissingFields(phoneRead, ai);
    // The phone's own weight stands.
    expect(merged.values[InBodyField.weight]?.value, 82.4);
    // A field the phone showed as a suspect line is not filled by a guess.
    expect(merged.values.containsKey(InBodyField.bmi), isFalse);
    // What the phone did not place at all is filled.
    expect(merged.values[InBodyField.bodyFatPercent]?.value, 21.5);
    expect(merged.values[InBodyField.bmr]?.value, 1750);
    expect(merged.text, phoneRead.text);
  });

  test('an empty model answer changes nothing at all', () {
    final InBodyRead merged = mergeMissingFields(
        phoneRead, const InBodyRead(values: <InBodyField, InBodyValue>{}));
    expect(identical(merged, phoneRead), isTrue);
  });

  test('a read is short when it failed or knows almost nothing', () {
    expect(
        readIsShort(const InBodyRead(
            values: <InBodyField, InBodyValue>{},
            failure: InBodyFailure.noTextSeen)),
        isTrue);
    expect(
        readIsShort(const InBodyRead(values: <InBodyField, InBodyValue>{
          InBodyField.weight: InBodyValue(value: 80),
        })),
        isTrue);
    expect(
        readIsShort(const InBodyRead(values: <InBodyField, InBodyValue>{
          InBodyField.weight: InBodyValue(value: 80),
          InBodyField.bodyFatPercent: InBodyValue(value: 20),
          InBodyField.bmr: InBodyValue(value: 1700),
        })),
        isFalse);
  });
}
