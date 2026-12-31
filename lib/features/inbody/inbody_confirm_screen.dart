import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/entitlements/entitlements.dart';
import '../../data/inbody/inbody_parser.dart';
import '../../models/inbody.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/entitlement_gate.dart';
import '../../data/inbody/ai_reader.dart';
import 'inbody_capture_screen.dart';
import 'inbody_send_screen.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

/// The numbers a camera read, in front of the member before anything is kept.
///
/// This is the screen the whole InBody feature hangs on: a read is a proposal,
/// not a record. Every field is editable, the ones the read was unsure about
/// say so, and the fields the report did not print are there to be typed. The
/// save button is the only way into the member's history.
class InBodyConfirmScreen extends StatefulWidget {
  const InBodyConfirmScreen({
    super.key,
    required this.api,
    required this.memberId,
    required this.read,
    this.photoBytes,
    this.emptyReason,
    this.aiUnavailable = false,
    this.aiNote,
    this.onRetry,
    this.onSaved,
  });

  final ApiClient api;
  final String memberId;
  final InBodyRead read;

  /// The picture the read came from, shown so the member can compare.
  final Uint8List? photoBytes;

  /// Why the read came back with nothing, when it did. Null means it found
  /// numbers. The screen turns it into a sentence that names the failure,
  /// because "no words in the picture" and "the reader did not run" are two
  /// different things to say to a member.
  final InBodyFailure? emptyReason;

  /// Whether the model was asked and could not answer. The line under the form
  /// says so beside the phone's own reason, so a member is not left thinking a
  /// blank form is the best this app can do.
  final bool aiUnavailable;

  /// What became of the model, when it was asked and did not deliver. Shown
  /// under the count line whatever the phone's reader found, because «قرينا ٣
  /// من ١٥» with no reason is the sentence that leaves a member guessing.
  final String? aiNote;

  /// Ask the model again. The screen that says «مفيش أرقام» has to be able to
  /// do something about it, or the member types fifteen numbers because a
  /// server was busy.
  final VoidCallback? onRetry;

  /// Where to go once the member has saved. Null keeps him here with the
  /// confirmation in view.
  final void Function(InBodyReading reading)? onSaved;

  @override
  State<InBodyConfirmScreen> createState() => _InBodyConfirmScreenState();
}

class _InBodyConfirmScreenState extends State<InBodyConfirmScreen> {
  final Map<InBodyField, TextEditingController> _fields =
      <InBodyField, TextEditingController>{};

  bool _saving = false;
  bool _saved = false;

  /// The day the report was measured.
  ///
  /// It starts on today because the app cannot read a date off a sheet yet, and
  /// it is his to change before saving: a report he photographs on Sunday for a
  /// measurement taken on Thursday must not enter his history as Sunday, or the
  /// chart he reads later is a chart of when he took pictures.
  DateTime _at = DateTime.now();
  InBodyReading? _savedReading;
  String _error = '';

  @override
  void initState() {
    super.initState();
    for (final InBodyField field in InBodyField.values) {
      final InBodyValue? value = widget.read.values[field];
      // Only a clean single anchor fills the box. A number the read was not
      // sure about starts empty, with the line it came from shown underneath,
      // because a member who presses save on a pre-filled wrong number is the
      // failure this screen exists to prevent.
      final bool clean = value != null && !value.shaky;
      _fields[field] = TextEditingController(
        text: clean ? _plain(value.value) : '',
      );
    }
  }

  @override
  void dispose() {
    for (final TextEditingController c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// 82.4 stays 82.4, 82.0 becomes 82: the member types the number the report
  /// printed, not a trailing zero the app added.
  static String _plain(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  double? _valueOf(InBodyField field) {
    final String raw = _fields[field]!.text.trim();
    if (raw.isEmpty) {
      return null;
    }
    return double.tryParse(raw.replaceAll(',', '.'));
  }

  bool get _canSave => _valueOf(InBodyField.weight) != null;

  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _at,
      firstDate: DateTime(now.year - 10),
      lastDate: now,
      helpText: 'تاريخ القياس',
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() => _at = picked);
  }

  Future<void> _save() async {
    if (!_canSave || _saving) {
      return;
    }
    setState(() {
      _saving = true;
      _error = '';
    });
    final Map<InBodyField, InBodyValue> values =
        <InBodyField, InBodyValue>{};
    for (final InBodyField field in InBodyField.values) {
      final double? v = _valueOf(field);
      if (v == null) {
        continue;
      }
      final InBodyValue? read = widget.read.values[field];
      // A number the member left as the camera found it keeps the read's
      // confidence, so the history can still say which numbers were shaky. A
      // number he typed is his own, and carries no doubt.
      final bool untouched = read != null && _plain(read.value) == _plain(v);
      values[field] = InBodyValue(
        value: v,
        confidence: untouched ? read.confidence : 1,
        raw: untouched ? read.raw : '',
      );
    }
    final InBodyReading reading = InBodyReading(
      id: 'ib-${DateTime.now().microsecondsSinceEpoch}',
      memberId: widget.memberId,
      at: _at,
      values: values,
    );
    try {
      await widget.api.saveInBodyReading(reading);
      if (!mounted) {
        return;
      }
      setState(() {
        _saved = true;
        _savedReading = reading;
        _saving = false;
      });
      widget.onSaved?.call(reading);
    } on Exception catch (e) {
      // A sentence, not the machine's exception: he needs to know the reading
      // did not save and that his numbers are still on screen to try again,
      // and the detail belongs in the log.
      debugPrint('InBody save failed: $e');
      if (!mounted) {
        return;
      }
      setState(() {
        _error = 'القراءة ما اتحفظتش. الأرقام اللي كتبتها لسه هنا — دوس حفظ '
            'تاني، ولو نفس الحكاية اقفل الصفحة وافتحها من جديد.';
        _saving = false;
      });
    }
  }

  /// How many of the numbers came off the sheet, said plainly.
  ///
  /// This is the whole tone of the screen: the read is a head start, not a
  /// verdict. Four of nineteen is a good head start and it says so; zero of
  /// nineteen is a blank form with the photo in front of him, not a failure
  /// he has to argue with.
  /// The line for this screen: the count when there is one, and the reason
  /// when there is not.
  ///
  /// A member who is handed a blank form is owed the whole story in one line:
  /// what the phone's reader did, and — when it happened — that the reader that
  /// would have finished the job was not reachable. «الذكاء الاصطناعي مش متاح
  /// دلوقتي» is not an excuse, it is the difference between "the app cannot do
  /// this" and "the app is not at its best right now".
  String _readLine() {
    final InBodyRead read = widget.read;
    if (read.values.isNotEmpty) {
      return readCountLine(read.values.length, InBodyField.values.length);
    }
    final InBodyFailure why = widget.emptyReason ?? read.failure;
    final String sentence = _emptySentence(why);
    final bool aiSaid = why == InBodyFailure.aiRefused ||
        why == InBodyFailure.aiUnreachable;
    if (!widget.aiUnavailable || aiSaid) {
      return sentence;
    }
    return 'الذكاء الاصطناعي مش متاح دلوقتي — $sentence';
  }

  static String _emptySentence(InBodyFailure why) {
    switch (why) {
      case InBodyFailure.noTextSeen:
        return 'القارئ ما لقاش كلام في الصورة. جرّب صورة أوضح، أو اكتب الأرقام '
            'بإيدك تحت.';
      case InBodyFailure.nothingPlaced:
        return 'لقينا كلام في الصورة، بس ما عرفناش نحدد أنهي رقم لأنهي قياس. '
            'اكتب الأرقام بإيدك تحت، أو جرّب صورة أوضح.';
      case InBodyFailure.recognizerFailed:
        return 'القارئ ما اشتغلش على الصورة دي. جرّب تاني، ولو نفس الحكاية '
            'اكتب الأرقام بإيدك — مفيش حاجة بتضيع.';
      case InBodyFailure.aiRefused:
        return 'القراءة بالذكاء الاصطناعي اترفضت من السيرفر. ده مش مشكلة نت — '
            'جرّب تاني، ولو نفس الحكاية اكتب الأرقام بإيدك تحت.';
      case InBodyFailure.aiUnreachable:
        return 'الذكاء الاصطناعي ما وصلوش. اتأكد من الشبكة وجرّب تاني، أو اكتب '
            'الأرقام بإيدك تحت.';
      case InBodyFailure.none:
        return 'مفيش أرقام اتقرت من الصورة. الصورة قدامك فوق — املأ اللي انت '
            'عارفه واحفظ.';
    }
  }

  static String readCountLine(int read, int total) {
    if (read == 0) {
      return 'مفيش أرقام اتقرت من الصورة. الصورة قدامك فوق — املأ اللي انت '
          'عارفه واحفظ.';
    }
    if (read == total) {
      return 'قرينا $total من $total. راجعهم واحفظ.';
    }
    return 'قرينا $read من $total — كمّل الباقي بإيدك.';
  }

  /// After the save: who gets it. The reading is already in his history, so
  /// leaving this screen without sending loses nothing.
  Future<void> _openSend() async {
    final InBodyReading? reading = _savedReading;
    if (reading == null || !mounted) {
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => InBodySendScreen(
          api: widget.api,
          memberId: widget.memberId,
          reading: reading,
        ),
      ),
    );
  }

  /// The sheet he photographed, full size, so a number can be checked against
  /// the paper without leaving the form.
  void _openPhoto(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (BuildContext dialog) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(12),
        child: InteractiveViewer(
          key: const Key('inbody-photo-viewer'),
          maxScale: 4,
          child: Image.memory(widget.photoBytes!, fit: BoxFit.contain),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        // One short form, built in full: the save button is never missing from
        // the tree, on a small screen or in a test.
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.lg,
            0,
            AppSpace.lg,
            AppSpace.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
            ScreenHeader(
              title: 'راجع الأرقام',
              subtitle: 'القراءة من صورة التقرير، مش من الكاميرا على طول',
              premium: true,
            ),
            const SizedBox(height: AppSpace.md),
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  // The sheet he photographed, on the same screen as the
                  // numbers, big enough to check one against the other. Tap
                  // opens it full size: the form stays behind the photo, not
                  // the other way round.
                  if (widget.photoBytes != null) ...<Widget>[
                    GestureDetector(
                      key: const Key('inbody-open-photo'),
                      onTap: () => _openPhoto(context),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.memory(
                          widget.photoBytes!,
                          width: double.infinity,
                          height: 380,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'دوس على الصورة تكبّرها وتقرا منها',
                      style: AppText.meta(t, size: 11),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Text(
                    'الخانات اللي مكتوب فيها «اتقرأ» جاية من الصورة — راجعها. '
                    'والباقي اكتبه من الورقة قدامك. مفيش حاجة بتتحفظ غير لما '
                    'تدوس حفظ.',
                    style: AppText.body(t, size: 12.5),
                  ),
                  // Manual first, with the read as a head start: the screen
                  // says how many of the numbers came off the sheet and leaves
                  // the rest to him. It never tells him the picture was bad
                  // when the truth is that four of nineteen were read.
                  const SizedBox(height: 10),
                  Text(
                    _readLine(),
                    key: const Key('inbody-read-count'),
                    style: AppText.meta(t, size: 13),
                  ),
                  if (widget.aiNote != null) ...<Widget>[
                    const SizedBox(height: 6),
                    Text(
                      widget.aiNote!,
                      key: const Key('inbody-ai-note'),
                      style: AppText.meta(t, size: 12.5)
                          .copyWith(color: t.accent),
                    ),
                  ],
                  if (widget.onRetry != null) ...<Widget>[
                    const SizedBox(height: 10),
                    AppButton(
                      key: const Key('inbody-retry'),
                      label: 'جرّب القراءة تاني',
                      tone: AppButtonTone.outline,
                      arrow: false,
                      height: 44,
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onRetry!();
                      },
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpace.md),
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'كل رقم في خانة — دوس عليه وعدّله',
                    key: const Key('inbody-edit-hint'),
                    style: AppText.caption(t, size: 13),
                  ),
                  const SizedBox(height: 10),
                  // The date first, because it is the one field that is not on
                  // the sheet in a form the app can read: it is his to set.
                  InkWell(
                    key: const Key('inbody-measured-at'),
                    borderRadius: AppRadius.pillAll,
                    onTap: _saved ? null : _pickDate,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.md,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: t.surface,
                        borderRadius: AppRadius.pillAll,
                        border: Border.all(color: t.border),
                      ),
                      child: Row(
                        children: <Widget>[
                          GymIcon(GymIcons.clock, size: 15, color: t.action),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'تاريخ القياس: ${fullDate(_at)}',
                              key: const Key('inbody-measured-at-label'),
                              style: AppText.label(t, size: 13),
                            ),
                          ),
                          Text('غيّره', style: AppText.meta(t, size: 12)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final InBodyField field in InBodyField.values)
                    _FieldRow(
                      field: field,
                      controller: _fields[field]!,
                      value: widget.read.values[field],
                      seenLine: widget.read.suspects[field],
                      onChanged: () => setState(() {}),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.md),
            Text(
              'الوزن هو الرقم الوحيد المطلوب. أي رقم تاني اتقرأ بيتحفظ زي ما '
              'هو، وأي رقم مش مطبوع في التقرير بيفضل فاضي — إحنا مش بنملا رقم '
              'مكانش موجود.',
              key: const Key('inbody-required-note'),
              style: AppText.caption(t, size: 13),
            ),
            const SizedBox(height: AppSpace.md),
            // What happens next, said before he taps rather than after.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                GymIcon(GymIcons.info, size: 14, color: t.textMuted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'لما تدوس حفظ، القراءة بتتحفظ في تاريخك عندك. بعدها إنت '
                    'اللي تختار مين يوصله: مدربك، الجيم، أو أخصائي تغذية. '
                    'مفيش حاجة بتتبعت لوحدها.',
                    key: const Key('inbody-after-save'),
                    style: AppText.caption(t, size: 13),
                  ),
                ),
              ],
            ),
            if (_error.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                _error,
                key: const Key('inbody-save-error'),
                style: AppText.meta(t, size: 13).copyWith(color: t.danger),
              ),
            ],
            if (_saved) ...<Widget>[
              const SizedBox(height: AppSpace.md),
              SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        GymIcon(GymIcons.check, size: 16, color: t.success),
                        const SizedBox(width: 6),
                        Text(
                          'اتحفظ في تاريخك',
                          key: const Key('inbody-saved'),
                          style: AppText.title(t, size: 14),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'الخطوة اللي بعدها إنك تختار مين يوصله: المدرب، الجيم، '
                      'أو أخصائي التغذية. مفيش حاجة بتتبعت لوحدها.',
                      style: AppText.meta(t, size: 13),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    AppButton(
                      key: const Key('inbody-choose-recipients'),
                      label: 'اختار مين يوصله',
                      tone: AppButtonTone.outline,
                      height: 40,
                      onPressed: _openSend,
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpace.lg),
            // The save sits under the content: on a short form a button
            // pinned to the foot of a tall viewport only leaves a void above
            // it.
            AppButton(
              key: const Key('inbody-save'),
              label: _saved ? 'اتحفظ' : 'احفظ في تاريخي',
              onPressed: _canSave && !_saved && !_saving ? _save : null,
            ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One number: what it is, what the read found, and whether to look again.
class _FieldRow extends StatelessWidget {
  const _FieldRow({
    required this.field,
    required this.controller,
    required this.value,
    required this.onChanged,
    this.seenLine,
  });

  final InBodyField field;
  final TextEditingController controller;
  final InBodyValue? value;

  /// The line the read saw for this field when it could not place the number.
  /// Shown under the empty box so he reads his own sheet rather than trusting
  /// a guess: «السطر اللي شفته: Weight 73.4 kg (55.0~68.0)».
  final String? seenLine;

  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final bool missing = value == null;
    final bool shaky = value?.shaky ?? false;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        field.unit.isEmpty
                            ? field.label
                            : '${field.label} · ${field.unit}',
                        style: AppText.label(t, size: 13),
                      ),
                    ),
                    // What the reader gave him is marked as such: a number he
                    // did not type should look like one, so he knows which
                    // ones to check against the paper.
                    if (!missing) ...<Widget>[
                      const SizedBox(width: 6),
                      Container(
                        key: Key('inbody-read-${field.name}'),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: t.tint,
                          borderRadius: AppRadius.pillAll,
                        ),
                        child: Text('اتقرأ',
                            style: AppText.meta(t, size: 10)),
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(
                width: 116,
                child: TextField(
                  key: Key('inbody-field-${field.name}'),
                  controller: controller,
                  onChanged: (_) => onChanged(),
                  textAlign: TextAlign.center,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  style: AppText.body(t, size: 15).copyWith(
                    fontWeight: FontWeight.w600,
                    color: missing ? t.textMuted : t.text,
                  ),
                  cursorColor: t.action,
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 12,
                    ),
                    hintText: 'اكتبه',
                    hintStyle: AppText.meta(t, size: 13),
                    filled: true,
                    fillColor: t.background,
                    // The same object in all three states: a box you can put a
                    // finger in. Only the border changes, so a number he can
                    // trust and one he must check are not two different kinds
                    // of thing.
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: t.borderStrong),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(
                        color: missing
                            ? t.border
                            : (shaky ? t.accent : t.borderStrong),
                        width: missing ? 1 : 1.4,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: t.action, width: 1.8),
                    ),
                  ),
                ),
              ),
            ],
          ),
          // Only a line the reader actually saw gets a note. An empty box needs
          // no caption: the «اكتبه» in the box and the line at the top of the
          // block already say what to do.
          if (missing && seenLine != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'شفت السطر ده ومقدرتش أحدد الرقم — اقراه واكتبه',
                    key: Key('inbody-check-${field.name}'),
                    style: AppText.caption(t, size: 13)
                        .copyWith(color: t.accent),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      seenLine!,
                      key: Key('inbody-seen-${field.name}'),
                      style: AppText.meta(t, size: 13),
                    ),
                  ),
                ],
              ),
            )
          else if (shaky)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: <Widget>[
                  GymIcon(GymIcons.star, size: 12, color: t.accent),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'القراءة مش واضحة — راجع الرقم',
                      key: Key('inbody-check-${field.name}'),
                      style: AppText.caption(t, size: 13)
                          .copyWith(color: t.accent),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The InBody feature as the member meets it: behind the premium line, with
/// the confirmation screen inside.
///
/// What a member without premium sees is the gate's own card, which names what
/// the feature does instead of showing a screen he cannot use.
class InBodyScreen extends StatelessWidget {
  const InBodyScreen({
    super.key,
    required this.api,
    required this.memberId,
    required this.read,
    this.photoBytes,
  });

  final ApiClient api;
  final String memberId;
  final InBodyRead read;
  final Uint8List? photoBytes;

  @override
  Widget build(BuildContext context) => EntitlementGate(
        api: api,
        feature: Feature.measurements,
        title: 'قراءة إن بودي',
        subtitle: 'اقرا تقريرك، راجع الأرقام، واحفظهم في تاريخك',
        builder: (BuildContext context) => InBodyCaptureScreen(
            aiReader: GeminiInBodyReader(),
          api: api,
          memberId: memberId,
        ),
      );
}
