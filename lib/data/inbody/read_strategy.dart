import '../../models/inbody.dart';
import 'inbody_parser.dart';

/// When the prepared copy of a photo is worth reading, and which of the two
/// reads the member ends up seeing.
///
/// The rule used to be: read the raw photo, and only try the prepared copy if
/// the raw read found nothing at all. A sheet that gave four numbers out of
/// fourteen is not a sheet that found nothing, so the prepared copy — the crop,
/// the straightening, the scale-up and the contrast that took one real photo
/// from 138 words to 180 — was never tried. That is the shape of "some numbers
/// come through and most do not".
///
/// So the test is completeness, not emptiness: a raw read that is missing
/// fields earns a second pass over the prepared copy, and the two reads are
/// merged field by field rather than one replacing the other.
/// Which copy of the photo a read is working on.
enum ReadPass {
  /// The photo as it was taken.
  raw,

  /// The prepared copy: cropped to the paper, straightened, scaled, with its
  /// contrast stretched.
  prepared,
}

/// The two-pass read, with the reading and the preparing passed in so the
/// orchestration can be tested without a phone: the recogniser is the one thing
/// that cannot run on a build machine.
class TwoPassRead {
  const TwoPassRead({
    required this.readPath,
    required this.preparePath,
    this.strategy = const ReadStrategy(),
  });

  final Future<InBodyRead> Function(String path) readPath;
  final Future<String> Function(String path) preparePath;
  final ReadStrategy strategy;

  Future<InBodyRead> run(
    String path, {
    void Function(ReadPass pass)? onPass,
  }) async {
    onPass?.call(ReadPass.raw);
    // A first read that throws is the recogniser failing outright: there is
    // nothing to fall back to, and the screen reports it as such.
    final InBodyRead raw = await readPath(path);
    if (!strategy.worthPreparing(raw)) {
      return raw;
    }
    String prepared;
    try {
      prepared = await preparePath(path);
    } catch (_) {
      // A preparation that fails leaves the member with the read he has.
      return raw;
    }
    if (prepared == path) {
      return raw;
    }
    onPass?.call(ReadPass.prepared);
    InBodyRead second;
    try {
      second = await readPath(prepared);
    } catch (_) {
      // The second pass failing must not cost him the first: a partial read he
      // can see and correct beats an error over a photo that already gave him
      // four numbers.
      return raw;
    }
    return strategy.merge(raw, second);
  }
}

class ReadStrategy {
  const ReadStrategy();

  /// Two readings of the same field within this much of each other are the
  /// same number read twice; beyond it they are two different claims.
  static const double _sameNumber = 0.05;

  /// Whether the raw read left enough on the table to be worth a second pass.
  ///
  /// Complete means every field the sheet prints: a read with everything has
  /// nothing to gain. Anything less is worth the extra second.
  bool worthPreparing(InBodyRead raw) =>
      raw.values.length < InBodyField.values.length;

  /// The read the member sees, given both.
  ///
  /// Per field, not per read: a prepared copy that reads the weight better and
  /// the body fat worse than the raw photo would, chosen as a whole, throw away
  /// the better weight. Where both read the same field, the more confident one
  /// wins; where only one did, its value is taken.
  InBodyRead merge(InBodyRead raw, InBodyRead prepared) {
    final Map<InBodyField, InBodyValue> values =
        <InBodyField, InBodyValue>{...prepared.values};
    final Map<InBodyField, String> disputed = <InBodyField, String>{};
    raw.values.forEach((InBodyField field, InBodyValue value) {
      final InBodyValue? other = values[field];
      if (other == null) {
        values[field] = value;
        return;
      }
      // Two copies of the same photo that disagree about the same number is a
      // number nobody should be given quietly. Confidence does not settle it:
      // a pass can be sure and wrong, and the one that is surest is not
      // reliably the one that is right. The field goes back to the member
      // empty, with what was printed under it, so he reads it off the paper.
      if ((other.value - value.value).abs() > _sameNumber) {
        values.remove(field);
        disputed[field] = other.raw.isNotEmpty
            ? other.raw
            : (value.raw.isNotEmpty ? value.raw : '${other.value}');
      } else if (value.confidence > other.confidence) {
        values[field] = value;
      }
    });
    // A field either read could not place stays a suspect, so the member can
    // read it off the paper himself. A field that is now a value is not one.
    final Map<InBodyField, String> suspects = <InBodyField, String>{
      ...prepared.suspects,
      ...raw.suspects,
      ...disputed,
    }..removeWhere((InBodyField f, String _) => values.containsKey(f));
    return InBodyRead(
      values: values,
      suspects: suspects,
      text: prepared.text.length >= raw.text.length ? prepared.text : raw.text,
      failure: values.isEmpty ? prepared.failure : InBodyFailure.none,
      rows: prepared.rows.length >= raw.rows.length ? prepared.rows : raw.rows,
    );
  }
}
