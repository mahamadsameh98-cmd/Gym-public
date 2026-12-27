import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/inbody_parser.dart';
import 'package:gym_reach/data/inbody/read_strategy.dart';
import 'package:gym_reach/models/inbody.dart';

/// Synthetic reads only: made-up numbers in made-up fields, so a real sheet is
/// never in a fixture.
InBodyRead _read(Map<InBodyField, double> values,
    {Map<InBodyField, double> confidence = const <InBodyField, double>{}}) {
  return InBodyRead(
    values: <InBodyField, InBodyValue>{
      for (final MapEntry<InBodyField, double> e in values.entries)
        e.key: InBodyValue(
          value: e.value,
          confidence: confidence[e.key] ?? 0.9,
        ),
    },
  );
}

void main() {
  const ReadStrategy strategy = ReadStrategy();
  _orchestration();

  test('a raw read that found some fields still earns the prepared pass', () {
    // The old rule was "raw found nothing", and this read found four of
    // fourteen — which is exactly what the member described as some numbers
    // coming through and most not.
    final InBodyRead raw = _read(<InBodyField, double>{
      InBodyField.weight: 82.4,
      InBodyField.skeletalMuscle: 35.1,
      InBodyField.bodyFatPercent: 21.2,
      InBodyField.bmi: 26.0,
    });
    expect(raw.values.length, lessThan(InBodyField.values.length));
    expect(strategy.worthPreparing(raw), isTrue);
  });

  test('a complete read is not read twice', () {
    final InBodyRead full = _read(<InBodyField, double>{
      for (final InBodyField f in InBodyField.values) f: 1,
    });
    expect(strategy.worthPreparing(full), isFalse);
  });

  test('two passes that disagree hand the field back instead of picking', () {
    // Raw: four fields, the weight a little off. Prepared: the weight right
    // and five more fields the raw pass never placed.
    final InBodyRead raw = _read(
      <InBodyField, double>{
        InBodyField.weight: 82.4,
        InBodyField.skeletalMuscle: 35.1,
        InBodyField.bodyFatPercent: 21.2,
        InBodyField.bmi: 26.0,
      },
      confidence: <InBodyField, double>{InBodyField.weight: 0.4},
    );
    final InBodyRead prepared = _read(
      <InBodyField, double>{
        InBodyField.weight: 83.1,
        InBodyField.bodyFatMass: 17.6,
        InBodyField.bodyWater: 45.2,
        InBodyField.visceralFat: 9,
        InBodyField.height: 178,
        InBodyField.age: 27,
      },
      confidence: <InBodyField, double>{InBodyField.weight: 0.9},
    );

    final InBodyRead merged = strategy.merge(raw, prepared);

    // Before: four fields, one of them the weight both passes claim.
    expect(raw.values.length, 4);
    // The weight is the one field the two passes disagree about, so it is not
    // resolved by confidence: it goes back to the member, with the printed
    // line under it, and everything else is merged.
    expect(merged.values.containsKey(InBodyField.weight), isFalse);
    expect(merged.suspects.containsKey(InBodyField.weight), isTrue);
    expect(merged.values.length, 8);
    // The fields only the prepared pass saw are now there.
    expect(merged.of(InBodyField.bodyFatMass), 17.6);
    expect(merged.of(InBodyField.height), 178);
    // And the fields only the raw pass saw survive.
    expect(merged.of(InBodyField.skeletalMuscle), 35.1);
    expect(merged.of(InBodyField.bmi), 26.0);
  });

  test('a confident disagreement is still a disagreement', () {
    final InBodyRead raw = _read(
      <InBodyField, double>{InBodyField.bodyFatPercent: 21.2},
      confidence: <InBodyField, double>{InBodyField.bodyFatPercent: 0.95},
    );
    final InBodyRead prepared = _read(
      <InBodyField, double>{InBodyField.bodyFatPercent: 12.1},
      confidence: <InBodyField, double>{InBodyField.bodyFatPercent: 0.5},
    );
    final InBodyRead merged = strategy.merge(raw, prepared);
    // 0.95 against 0.5 is a confident disagreement, not a winner: the number
    // is left for the member either way.
    expect(merged.values.containsKey(InBodyField.bodyFatPercent), isFalse);
    expect(merged.suspects.containsKey(InBodyField.bodyFatPercent), isTrue);
  });

  test('the same number read twice keeps the more confident copy', () {
    final InBodyRead raw = _read(
      <InBodyField, double>{InBodyField.weight: 82.4},
      confidence: <InBodyField, double>{InBodyField.weight: 0.6},
    );
    final InBodyRead prepared = _read(
      <InBodyField, double>{InBodyField.weight: 82.4},
      confidence: <InBodyField, double>{InBodyField.weight: 0.95},
    );
    final InBodyRead merged = strategy.merge(raw, prepared);
    expect(merged.of(InBodyField.weight), 82.4);
    expect(merged.values[InBodyField.weight]!.confidence, 0.95);
  });

  test('a field neither pass could place stays a suspect, not a value', () {
    final InBodyRead raw = InBodyRead(
      values: <InBodyField, InBodyValue>{
        InBodyField.weight: const InBodyValue(value: 82.4),
      },
      suspects: const <InBodyField, String>{
        InBodyField.bodyFatMass: 'دهون الجسم 17.6',
      },
    );
    final InBodyRead prepared = InBodyRead(
      values: <InBodyField, InBodyValue>{
        InBodyField.bodyFatMass: const InBodyValue(value: 17.6),
      },
    );
    final InBodyRead merged = strategy.merge(raw, prepared);
    expect(merged.of(InBodyField.bodyFatMass), 17.6);
    // It became a value, so it is no longer offered as something to read by
    // hand.
    expect(merged.suspects.containsKey(InBodyField.bodyFatMass), isFalse);
  });
}

/// The orchestration, with the recogniser and the document step faked: this is
/// the only way to prove the fallbacks on a machine that cannot run ML Kit.
void _orchestration() {
  InBodyRead partial() => _read(<InBodyField, double>{
        InBodyField.weight: 82.4,
        InBodyField.bmi: 26.0,
      });

  InBodyRead fuller() => _read(<InBodyField, double>{
        InBodyField.weight: 82.4,
        InBodyField.bmi: 26.0,
        InBodyField.height: 178,
        InBodyField.age: 27,
      });

  test('a complete first read never prepares or reads a second time', () async {
    int reads = 0;
    int prepares = 0;
    final TwoPassRead pass = TwoPassRead(
      readPath: (String p) async {
        reads++;
        return _read(<InBodyField, double>{
          for (final InBodyField f in InBodyField.values) f: 1,
        });
      },
      preparePath: (String p) async {
        prepares++;
        return '$p.prepared';
      },
    );
    final InBodyRead out = await pass.run('photo.jpg');
    expect(out.values.length, InBodyField.values.length);
    expect(reads, 1);
    expect(prepares, 0);
  });

  test('an incomplete first read is followed by the prepared copy', () async {
    int reads = 0;
    final List<ReadPass> reported = <ReadPass>[];
    final TwoPassRead pass = TwoPassRead(
      readPath: (String p) async {
        reads++;
        return p.endsWith('.prepared') ? fuller() : partial();
      },
      preparePath: (String p) async => '$p.prepared',
    );
    final InBodyRead out =
        await pass.run('photo.jpg', onPass: reported.add);
    expect(reads, 2);
    expect(reported, <ReadPass>[ReadPass.raw, ReadPass.prepared]);
    // Both passes read the weight the same way, so it stands; the fields only
    // the prepared copy saw are added.
    expect(out.of(InBodyField.weight), 82.4);
    expect(out.of(InBodyField.height), 178);
    expect(out.values.length, 4);
  });

  test('a preparation that cannot produce a copy leaves the first read', () async {
    final TwoPassRead pass = TwoPassRead(
      readPath: (String p) async => partial(),
      preparePath: (String p) async => p,
    );
    final InBodyRead out = await pass.run('photo.jpg');
    expect(out.values.length, 2);
  });

  test('a preparation that throws leaves the first read', () async {
    final TwoPassRead pass = TwoPassRead(
      readPath: (String p) async => partial(),
      preparePath: (String p) async => throw StateError('scan failed'),
    );
    final InBodyRead out = await pass.run('photo.jpg');
    expect(out.values.length, 2);
  });

  test('a second read that throws does not cost the member the first', () async {
    final TwoPassRead pass = TwoPassRead(
      readPath: (String p) async {
        if (p.endsWith('.prepared')) {
          throw StateError('recogniser failed');
        }
        return partial();
      },
      preparePath: (String p) async => '$p.prepared',
    );
    final InBodyRead out = await pass.run('photo.jpg');
    expect(out.values.length, 2);
    expect(out.of(InBodyField.weight), 82.4);
  });
}
