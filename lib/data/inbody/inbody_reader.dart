import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart' show Rect;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'document_scan.dart';
import 'read_strategy.dart';
import 'inbody_parser.dart';

/// Turns the photo of a printed report into the text the parser reads.
///
/// The reading happens on the phone: the picture never leaves the device, and
/// the recognition works with no network. What comes back is text, nothing
/// more; [parseInBodyText] decides which number is which.
abstract class InBodyReader {
  /// Reads the report in the picture at [imagePath].
  ///
  /// An empty read means the picture held no readable text; the screen says so
  /// and lets the member type the numbers instead of failing silently.
  Future<InBodyRead> read(
    String imagePath, {
    void Function(ReadPass pass)? onPass,
  });

  /// Where the words sit in a picture handed straight to the model.
  ///
  /// The picture that would be sent to an AI reader is cut down first, and
  /// finding what to cut means reading the exact bytes that would leave. A
  /// reader with no recogniser of its own returns nothing, and the caller then
  /// sends nothing rather than sending a picture it could not check.
  Future<List<TextRow>> rowsOf(Uint8List bytes) async => const <TextRow>[];

  /// Releases the model. Called when the screen that used it goes away.
  Future<void> close();
}

/// The real reader: Google's on-device text recognition, Latin script.
///
/// Latin is the script on the printed reports this app reads: the labels are
/// English on every InBody sheet, and the numbers are digits. An Arabic-printed
/// sheet's labels are still read as Latin letters by this model only when they
/// are printed in Latin; a report printed entirely in Arabic script would need
/// the Arabic model, which is a second dependency and a second download.
class OnDeviceInBodyReader implements InBodyReader {
  OnDeviceInBodyReader({this.prepareFirst = false})
      : _recognizer = TextRecognizer(script: TextRecognitionScript.latin);

  final TextRecognizer _recognizer;

  /// The document step, so the recogniser is handed a page and not a photo of
  /// a page on a bedsheet.
  final DocumentScan _scan = const DocumentScan();

  final ReadStrategy _strategy = const ReadStrategy();

  /// Whether the document step runs before the recogniser.
  ///
  /// Off by default. ML Kit does its own detection and preprocessing on a
  /// bitmap, and the step in front of it crops, greyscales, upscales and
  /// stretches contrast first: a good crop helps it, a wrong one deletes the
  /// page before the model ever sees it. So the raw photo is read first, and
  /// the prepared copy is only tried when the raw read comes back with
  /// nothing. Both paths are in the code and the switch is a constructor
  /// argument, so the question can be answered with a measurement instead of
  /// an opinion.
  final bool prepareFirst;

  @override
  Future<InBodyRead> read(
    String imagePath, {
    void Function(ReadPass pass)? onPass,
  }) async {
    if (prepareFirst) {
      onPass?.call(ReadPass.raw);
      return _readPath(await _prepare(imagePath));
    }
    return TwoPassRead(
      readPath: _readPath,
      preparePath: _prepare,
    ).run(imagePath, onPass: onPass);
  }

  @override
  Future<List<TextRow>> rowsOf(Uint8List bytes) async {
    final Directory dir = Directory.systemTemp.createTempSync('inbody-rows');
    final File file = File('${dir.path}/sheet.png')..writeAsBytesSync(bytes);
    try {
      return await _rowsAt(file.path);
    } finally {
      try {
        dir.deleteSync(recursive: true);
      } catch (_) {
        // A temp directory that will not go is the system's business.
      }
    }
  }

  Future<InBodyRead> _readPath(String path) async {
    final List<TextRow> rows = await _rowsAt(path);
    return parseInBody(rows).withRows(rows);
  }

  Future<List<TextRow>> _rowsAt(String path) async {
    final InputImage input = InputImage.fromFilePath(path);
    final RecognizedText text = await _recognizer.processImage(input);
    // The words and where they sat, not just the words: on a three-column
    // sheet the reading order is not the page order, and a number is only the
    // value of the label it sits beside.
    final List<TextRow> rows = <TextRow>[];
    for (final TextBlock block in text.blocks) {
      for (final TextLine line in block.lines) {
        final List<TextWord> words = <TextWord>[];
        for (final TextElement element in line.elements) {
          final Rect box = element.boundingBox;
          words.add(TextWord(
            element.text,
            TextBox(
              left: box.left,
              top: box.top,
              right: box.right,
              bottom: box.bottom,
            ),
          ));
        }
        if (words.isEmpty && line.text.trim().isNotEmpty) {
          final Rect box = line.boundingBox;
          words.add(TextWord(
            line.text.trim(),
            TextBox(
              left: box.left,
              top: box.top,
              right: box.right,
              bottom: box.bottom,
            ),
          ));
        }
        if (words.isNotEmpty) {
          rows.add(TextRow(words));
        }
      }
    }
    return rows;
  }

  /// The prepared copy, written where the recogniser can read it. The original
  /// photo is never modified: a read that goes wrong is traced back to what the
  /// member actually photographed.
  Future<String> _prepare(String path) async {
    try {
      final Uint8List original = await File(path).readAsBytes();
      final Uint8List prepared = await _scan.prepare(original, cacheKey: path);
      if (prepared.isEmpty || identical(prepared, original)) {
        return path;
      }
      final Directory dir = Directory.systemTemp.createTempSync('inbody-scan');
      final File out = File('${dir.path}/sheet.png')..writeAsBytesSync(prepared);
      return out.path;
    } catch (_) {
      // A preparation that fails leaves the original in place: the member
      // still gets a read, just a poorer one.
      return path;
    }
  }

  @override
  Future<void> close() => _recognizer.close();
}
