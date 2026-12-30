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
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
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
''';

/// The schema the model answers in: one optional number per field the parser
/// knows, so a missing number is a missing key and not a zero.
Schema get inBodyAiSchema => Schema.object(
      properties: <String, Schema>{
        for (final InBodyField field in InBodyField.values)
          field.name: Schema.number(),
      },
      optionalProperties: <String>[
        for (final InBodyField field in InBodyField.values) field.name,
      ],
    );

/// The token App Check hands out, or an exception when it cannot hand one out.
typedef InBodyAppCheckToken = Future<String?> Function();

/// The request that carries the picture, and whether it carries an App Check
/// token with it. Injected so a test can prove the request goes without one.
typedef InBodyAiSend = Future<String?> Function({
  required bool appCheck,
  required Uint8List image,
});

/// The real reader, over Firebase AI Logic.
class GeminiInBodyReader implements InBodyAiReader {
  GeminiInBodyReader({InBodyAppCheckToken? appCheckToken, InBodyAiSend? send})
      : _appCheckToken = appCheckToken ?? _deviceAppCheckToken,
        _send = send ?? _sendThroughFirebaseAI;

  final InBodyAppCheckToken _appCheckToken;
  final InBodyAiSend _send;

  @override
  Future<InBodyRead> read(Uint8List image) async {
    // The token is asked for here, outside the request, and its failure is
    // caught here: the model is asked either way. A device that cannot attest
    // is a device with no doorbell, not a device that may not ask.
    final bool withAppCheck = await _appCheckAnswers();
    try {
      final String? text = await _send(appCheck: withAppCheck, image: image);
      return readAiAnswer(text ?? '');
    } on FirebaseAIException catch (e) {
      // The request reached Google and Google said no. That is the one failure
      // that is not the member's network, and he is told so.
      debugPrint('InBody AI refused: $e');
      return const InBodyRead(
        values: <InBodyField, InBodyValue>{},
        failure: InBodyFailure.aiRefused,
      );
    } catch (e) {
      debugPrint('InBody AI did not answer: $e');
      return const InBodyRead(
        values: <InBodyField, InBodyValue>{},
        failure: InBodyFailure.aiUnreachable,
      );
    }
  }

  /// Whether App Check can hand out a token right now.
  ///
  /// False is not an error the member hears about: it only decides whether the
  /// request carries the token.
  Future<bool> _appCheckAnswers() async {
    try {
      final String? token = await _appCheckToken();
      return token != null && token.isNotEmpty;
    } catch (e) {
      debugPrint('App Check token unavailable: $e');
      return false;
    }
  }

  @override
  Future<void> close() async {}
}

/// The App Check token as the phone hands it out.
Future<String?> _deviceAppCheckToken() => FirebaseAppCheck.instance.getToken();

/// A second Firebase app for the request that goes out without App Check.
///
/// It is the same project and the same key: the only thing it lacks is the App
/// Check service, which is what makes the SDK send the request without a token.
const String _bareAppName = 'gymreach-ai-no-appcheck';

Future<FirebaseApp> _appWithoutAppCheck() async {
  try {
    return Firebase.app(_bareAppName);
  } catch (_) {
    return Firebase.initializeApp(
      name: _bareAppName,
      options: Firebase.app().options,
    );
  }
}

/// The request itself, through Firebase AI Logic.
Future<String?> _sendThroughFirebaseAI({
  required bool appCheck,
  required Uint8List image,
}) async {
  final FirebaseAI ai = appCheck
      ? FirebaseAI.googleAI()
      : FirebaseAI.googleAI(app: await _appWithoutAppCheck());
  final GenerativeModel model = ai.generativeModel(
    model: inBodyAiModel,
    generationConfig: GenerationConfig(
      responseMimeType: 'application/json',
      responseSchema: inBodyAiSchema,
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
  return response.text;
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
  Object? decoded;
  try {
    decoded = jsonDecode(text);
  } on FormatException {
    return const InBodyRead(
      values: <InBodyField, InBodyValue>{},
      failure: InBodyFailure.nothingPlaced,
    );
  }
  if (decoded is! Map<String, dynamic>) {
    return const InBodyRead(
      values: <InBodyField, InBodyValue>{},
      failure: InBodyFailure.nothingPlaced,
    );
  }
  final Map<InBodyField, InBodyValue> values = <InBodyField, InBodyValue>{};
  for (final InBodyField field in InBodyField.values) {
    final Object? raw = decoded[field.name];
    if (raw is! num) {
      continue;
    }
    final double value = raw.toDouble();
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
