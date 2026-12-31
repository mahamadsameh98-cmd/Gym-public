// The second reader: the one that runs when the phone's own eyes come up short.
//
// The on-device reader is the default and stays the default. This one is asked
// only after a read that could not place the numbers, and only after the member
// has said yes on a screen that tells him the picture leaves the phone. What it
// returns is merged into the fields the on-device read missed; it never replaces
// a number the phone already read, and nothing it produces is saved before the
// member confirms on the same screen he already knows.
//
// The key is not in the app: the request goes through Firebase AI Logic, and the
// Gemini key lives in the console.
//
// App Check is a doorbell here, not a key. The token is fetched before the
// request, and a phone that cannot get one still asks the model: the token
// rides along when there is one. A member's numbers must not depend on a
// registration in a console, and the request is what the server judges.

import 'dart:convert';
import 'dart:io';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart';

import '../../models/inbody.dart';
import 'inbody_parser.dart';

/// Reads a report picture somewhere other than the phone.
abstract class InBodyAiReader {
  /// The fields this reader could place. Empty when it could not read anything.
  Future<InBodyRead> read(Uint8List image);

  Future<void> close();
}

/// The model, in one constant: a name that moves with the platform is a build
/// that stops working without a commit.
const String inBodyAiModel = 'gemini-3.5-flash-lite';

/// What the model is asked, and the only thing it is asked.
const String inBodyAiPrompt = '''
You read a printed InBody body-composition report from a photo.
Return only the numbers the sheet prints, in the units it prints them.
- weight, skeletalMuscle, bodyFatMass in kilograms
- bodyWater in litres
- bodyFatPercent, visceralFat, inBodyScore, waistHip as printed (percent, level, score, ratio)
- bmi, height (centimetres), age (years), targetWeight, fatControl, muscleControl (kilograms), bmr (kcal)
If a number is not printed on the sheet, leave it out. Never estimate a value
that is not printed. Ignore every other number on the page.
Write every number as it is printed: at most two decimal places — 72.4, never
72.40000000000001. A long decimal fills the answer and cuts the rest off.
''';

/// There is no response schema, on purpose.
///
/// It was one: an object with an optional number per field. On the model this
/// app uses, that schema is what broke the reader. Asked for a NUMBER, the
/// model writes the full float expansion of the first value — three hundred
/// digits for 60.6 — and stops, so a sheet with fifteen numbers came back with
/// one. Asked for JSON with no schema at all, the same photo and the same
/// prompt return all fifteen, as strings, in fourteen hundred tokens.
///
/// So the shape is asked for in words and checked here: every value that reads
/// as a number is a number, whatever the model wrapped it in.

/// The token App Check hands out, or an exception when it cannot hand one out.
typedef InBodyAppCheckToken = Future<String?> Function();

/// The request that carries the picture. Injected so a test can prove what the
/// reader does with an answer and with a failure, without a network.
typedef InBodyAiSend = Future<String?> Function({required Uint8List image});

/// The real reader, over Firebase AI Logic.
///
/// Nothing here initialises Firebase and nothing here fetches a token: the
/// SDK asks for the App Check token itself, on the app that is already running,
/// and a request that cannot be attested fails as a request — it does not
/// create a second Firebase app at read time, which is what crashed the app on
/// a real phone in 2.5.6.
class GeminiInBodyReader implements InBodyAiReader {
  GeminiInBodyReader({InBodyAiSend? send, this.onFailure, this.onAnswer})
      : _send = send ?? _sendThroughFirebaseAI;

  final InBodyAiSend _send;

  /// What the SDK actually said, when it said anything. The member never sees
  /// it — his sentence is the failure's, not the machine's — but a device test
  /// and a bug report need the server's own words, and this is the only place
  /// they exist before they are turned into a sentence.
  final void Function(Object error)? onFailure;

  /// What the model actually said, before this app decided what it means.
  /// A device test needs it: «0 من 15» and «الرد كان نثر مش JSON» are two very
  /// different bugs, and only the raw answer tells them apart.
  final void Function(String answer)? onAnswer;

  /// How long the second ask waits when Google says it is busy.
  static const Duration busyWait = Duration(milliseconds: 1200);

  @override
  Future<InBodyRead> read(Uint8List image) async {
    InBodyRead read = await _readOnce(image);
    // Google's free tier answers «overloaded» under load, and the next ask a
    // second later usually works. One retry, only for that answer: a refusal
    // about the request itself is not a queue, and retrying it just doubles the
    // wait before the member is told.
    if (read.failure == InBodyFailure.aiRefused && _refusalWasBusy) {
      await Future<void>.delayed(busyWait);
      read = await _readOnce(image);
    }
    return read;
  }

  /// The last refusal the server gave, so a retry can tell «busy» from «no».
  String _lastRefusal = '';

  bool get _refusalWasBusy =>
      _busy.any((String word) => _lastRefusal.contains(word));

  static const Set<String> _busy = <String>{
    '429',
    'resource_exhausted',
    'overloaded',
    'quota',
  };

  Future<InBodyRead> _readOnce(Uint8List image) async {
    try {
      final String? text = await _send(image: image);
      onAnswer?.call(text ?? '');
      return readAiAnswer(text ?? '');
    } on FirebaseAIException catch (e) {
      _lastRefusal = '$e'.toLowerCase();
      // The request reached Google and Google said no. That is the one failure
      // that is not the member's network, and he is told so.
      debugPrint('InBody AI refused: $e');
      onFailure?.call(e);
      return const InBodyRead(
        values: <InBodyField, InBodyValue>{},
        failure: InBodyFailure.aiRefused,
      );
    } catch (e) {
      // Anything else — no network, a token that could not be attested, a
      // device with no Play services — is a read that did not happen. It is
      // never an exception the member sees, and never a crash.
      debugPrint('InBody AI did not answer: $e');
      onFailure?.call(e);
      return const InBodyRead(
        values: <InBodyField, InBodyValue>{},
        failure: InBodyFailure.aiUnreachable,
      );
    }
  }

  @override
  Future<void> close() async {}
}

/// The request itself, through Firebase AI Logic.
Future<String?> _sendThroughFirebaseAI({required Uint8List image}) async {
  final GenerativeModel model = FirebaseAI.googleAI().generativeModel(
    model: inBodyAiModel,
    generationConfig: GenerationConfig(
      responseMimeType: 'application/json',
      temperature: 0,
    ),
  );
  final GenerateContentResponse response = await model.generateContent(
    <Content>[
      Content.multi(<Part>[
        TextPart(inBodyAiPrompt),
        InlineDataPart('image/png', image),
      ]),
    ],
  );
  // The answer, and not the model's thinking. A thinking part is text too, and
  // reading it as part of the answer is how a request that worked comes back as
  // "no numbers": the thinking is prose, the answer is the JSON, and only one
  // of them can be decoded.
  final StringBuffer answer = StringBuffer();
  for (final Candidate candidate in response.candidates) {
    for (final Part part in candidate.content.parts) {
      if (part is TextPart && part.isThought != true) {
        answer.write(part.text);
      }
    }
  }
  if (answer.isEmpty) {
    return response.text;
  }
  return answer.toString();
}

/// Why the picture was never read, when the model was asked and could not help.
///
/// Two different stories share one empty form: a server that said no, and a
/// phone that could not reach it. The first is not the member's network, and a
/// sentence that blames his connection would send him to fix the wrong thing.
InBodyFailure? aiFailureOf(Object error) {
  if (error is FirebaseAIException) {
    return InBodyFailure.aiRefused;
  }
  if (error is SocketException || error is HttpException) {
    return InBodyFailure.aiUnreachable;
  }
  return null;
}

/// Which sentence explains a read that came up empty.
///
/// The server's refusal is the member's news even when the phone's own reader
/// also came up empty: it says the attempt that was supposed to work was
/// refused. A phone that could not reach the model explains the empty form only
/// when the phone's reader itself did not run; a reader that ran and found
/// nothing has the better sentence.
InBodyFailure reasonForEmptyRead(InBodyFailure device, InBodyFailure? ai) {
  if (ai == InBodyFailure.aiRefused) {
    return InBodyFailure.aiRefused;
  }
  if (ai == InBodyFailure.aiUnreachable &&
      device == InBodyFailure.recognizerFailed) {
    return InBodyFailure.aiUnreachable;
  }
  return device;
}

/// The model's answer, turned into the same read the confirm screen already
/// knows. Pure, so the merge is testable without a model or a phone.
InBodyRead readAiAnswer(String raw) {
  final String text = raw.trim();
  if (text.isEmpty) {
    return const InBodyRead(
      values: <InBodyField, InBodyValue>{},
      failure: InBodyFailure.noTextSeen,
    );
  }
  Map<String, dynamic>? decoded;
  for (final String candidate in _jsonCandidates(text)) {
    try {
      final Object? answer = jsonDecode(candidate);
      if (answer is Map<String, dynamic>) {
        decoded = answer;
        break;
      }
    } on FormatException {
      // The next shape of the same answer, if there is one.
    }
  }
  if (decoded == null) {
    return const InBodyRead(
      values: <InBodyField, InBodyValue>{},
      failure: InBodyFailure.nothingPlaced,
    );
  }
  final Map<InBodyField, InBodyValue> values = <InBodyField, InBodyValue>{};
  for (final InBodyField field in InBodyField.values) {
    final Object? raw = decoded[field.name];
    // A number, or a number written as text: with no schema the model answers
    // «"weight": "60.6"», and that is the same reading as 60.6.
    final double? parsed = raw is num
        ? raw.toDouble()
        : (raw is String ? double.tryParse(raw.trim()) : null);
    if (parsed == null) {
      continue;
    }
    final double value = parsed;
    if (!value.isFinite || value <= 0) {
      continue;
    }
    values[field] = InBodyValue(
      value: value,
      // Read by a model, not by the phone's own eyes: the member checks it, so
      // it is marked as one to look at rather than trusted quietly.
      confidence: 0.5,
      raw: 'AI',
    );
  }
  return InBodyRead(
    values: values,
    failure: values.isEmpty ? InBodyFailure.nothingPlaced : InBodyFailure.none,
  );
}

/// The JSON object inside an answer, whatever the model wrapped it in, in the
/// order worth trying.
///
/// A model asked for JSON usually answers with JSON, and sometimes with JSON
/// inside a fenced block or behind a sentence. That is not a failed read — the
/// numbers are all there — so the object is taken out before it is decoded.
///
/// The second shape is the one a real phone produced: the model wrote one
/// number as a three-hundred-digit decimal, ran out of room, and the object
/// never closed. That answer had the member's weight in it and placed nothing.
/// So an unterminated object is tried closed as it stands, and then with its
/// last half-written field dropped.
List<String> _jsonCandidates(String text) {
  final int start = text.indexOf('{');
  if (start < 0) {
    return const <String>[];
  }
  final String body = text.substring(start);
  final String? whole = _firstObject(body);
  if (whole != null) {
    return <String>[whole];
  }
  final int lastComma = body.lastIndexOf(',');
  final int lastOpen = body.lastIndexOf('{');
  final int cut = lastComma > lastOpen ? lastComma : lastOpen + 1;
  return <String>[
    '$body}',
    '${body.substring(0, cut)}}',
  ];
}

/// The first complete `{...}` in [text], braces balanced and strings respected.
String? _firstObject(String text) {
  int depth = 0;
  bool inString = false;
  bool escaped = false;
  for (int i = 0; i < text.length; i++) {
    final String ch = text[i];
    if (inString) {
      if (escaped) {
        escaped = false;
      } else if (ch == r'\') {
        escaped = true;
      } else if (ch == '"') {
        inString = false;
      }
      continue;
    }
    if (ch == '"') {
      inString = true;
    } else if (ch == '{') {
      depth++;
    } else if (ch == '}') {
      depth--;
      if (depth == 0) {
        return text.substring(0, i + 1);
      }
    }
  }
  return null;
}

/// The on-device read with the model's fields filling only what it missed.
///
/// A field the phone placed is never overwritten, and a field the phone could
/// not place but showed as a suspect line is not filled either: the member has
/// that line on his screen, and a model's guess must not stand in for it.
InBodyRead mergeMissingFields(InBodyRead onDevice, InBodyRead fromAi) {
  if (fromAi.values.isEmpty) {
    return onDevice;
  }
  final Map<InBodyField, InBodyValue> merged =
      Map<InBodyField, InBodyValue>.of(onDevice.values);
  for (final MapEntry<InBodyField, InBodyValue> entry
      in fromAi.values.entries) {
    if (merged.containsKey(entry.key) ||
        onDevice.suspects.containsKey(entry.key)) {
      continue;
    }
    merged[entry.key] = entry.value;
  }
  return InBodyRead(
    values: merged,
    suspects: onDevice.suspects,
    text: onDevice.text,
    failure: merged.isEmpty ? onDevice.failure : InBodyFailure.none,
    rows: onDevice.rows,
  );
}

/// Whether a read is short enough that asking the model is worth the member's
/// picture: the weight is the one number the app cannot work without, and a
/// read that has it plus nothing else is a sheet it half understood.
/// Whether the read left anything on the sheet.
///
/// The AI reader used to be offered only on a *short* read — one that failed,
/// lost the weight, or found fewer than three numbers. A sheet that gave the
/// weight and three numbers and lost the other fifteen was "not short", so the
/// member was handed a half-filled form and never asked about the reader that
/// could have finished it. Every missing field is a reason to ask.
bool readIsIncomplete(InBodyRead read) {
  if (read.failure != InBodyFailure.none) {
    return true;
  }
  return read.values.length < InBodyField.values.length;
}

bool readIsShort(InBodyRead read) {
  if (read.failure != InBodyFailure.none) {
    return true;
  }
  if (!read.values.containsKey(InBodyField.weight)) {
    return true;
  }
  return read.values.length < 3;
}
