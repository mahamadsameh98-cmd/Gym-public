// When Google is busy, ask once more before telling the member.
//
// The free tier answers «overloaded» (429) under load, and the app used to turn
// that straight into a fallback: the phone's own reader filled three of fifteen
// boxes and the member saw a nearly empty form with no explanation. One retry,
// only for that answer, is the difference between a queue and a broken reader.

import 'dart:typed_data';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/inbody/ai_reader.dart';
import 'package:gym_reach/data/inbody/inbody_parser.dart';
import 'package:gym_reach/models/inbody.dart';

void main() {
  test('a busy server is asked again and the second answer is used', () async {
    int calls = 0;
    final GeminiInBodyReader reader = GeminiInBodyReader(
      send: ({required Uint8List image}) async {
        calls++;
        if (calls == 1) {
          throw FirebaseAIException(
              '429 RESOURCE_EXHAUSTED: Gemini Developer API is overloaded');
        }
        return '{"weight": "72.4", "bmi": "23.6"}';
      },
    );
    final InBodyRead read = await reader.read(Uint8List.fromList(<int>[1]));
    expect(calls, 2, reason: 'one retry, not a loop');
    expect(read.of(InBodyField.weight), 72.4);
    expect(read.failure, InBodyFailure.none);
  });

  test('a refusal that is not «busy» is not retried', () async {
    int calls = 0;
    final GeminiInBodyReader reader = GeminiInBodyReader(
      send: ({required Uint8List image}) async {
        calls++;
        throw FirebaseAIException('PERMISSION_DENIED: the key is not allowed');
      },
    );
    final InBodyRead read = await reader.read(Uint8List.fromList(<int>[1]));
    expect(calls, 1, reason: 'a refused request is not a queue');
    expect(read.failure, InBodyFailure.aiRefused);
  });

  test('two busy answers end the same way, and say so', () async {
    int calls = 0;
    final GeminiInBodyReader reader = GeminiInBodyReader(
      send: ({required Uint8List image}) async {
        calls++;
        throw FirebaseAIException('429 RESOURCE_EXHAUSTED: overloaded');
      },
    );
    final InBodyRead read = await reader.read(Uint8List.fromList(<int>[1]));
    expect(calls, 2);
    expect(read.failure, InBodyFailure.aiRefused);
    expect(read.values, isEmpty);
  });
}
