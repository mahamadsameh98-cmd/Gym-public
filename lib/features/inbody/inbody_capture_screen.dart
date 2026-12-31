import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../data/api_client.dart';
import 'ai_consent_screen.dart';
import 'inbody_read_stages.dart';
import '../../data/inbody/read_strategy.dart';
import '../../data/inbody/capture_quality.dart';
import 'inbody_camera_screen.dart';
import '../../data/inbody/image_size.dart';
import '../../data/inbody/inbody_parser.dart';
import '../../data/inbody/ai_reader.dart';
import '../../data/inbody/document_scan.dart';
import '../../data/inbody/inbody_reader.dart';
import '../../data/inbody/picture_bound.dart';
import '../../data/inbody/personal_header.dart';
import '../../data/demo_flags.dart';
import '../../data/inbody/last_read_store.dart';
import '../../models/inbody.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../dashboards/scan_camera_state.dart' show openAppSettingsPage;
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import 'inbody_confirm_screen.dart';

/// The step before the numbers: photograph the printed report.
///
/// The photo is the input to a read, never a record. What the read finds goes
/// to the confirmation screen, where the member sees and corrects it; if the
/// photo holds nothing readable the screen says so and still lets him type the
/// numbers himself, so a bad picture costs him a minute rather than the feature.
class InBodyCaptureScreen extends StatefulWidget {
  const InBodyCaptureScreen({
    super.key,
    required this.api,
    required this.memberId,
    this.reader,
    this.aiReader,
    this.initialPhotoPath,
    this.pickPhoto,
    this.previewScore,
    this.pictureForAi,
  });

  final ApiClient api;
  final String memberId;

  /// The reader, injectable so a test can stand in for the camera model.
  final InBodyReader? reader;

  /// The reader that runs only after the member agrees to send the picture.
  /// A test hands in its own; the app uses the model behind Firebase AI Logic.
  final InBodyAiReader? aiReader;

  /// A photo already taken, for a test or a preview.
  final String? initialPhotoPath;

  /// Where the photo comes from. The app uses the system camera or gallery; a
  /// test hands in a path, which is the only way to test that taking a picture
  /// starts the read without a second tap.
  final Future<String?> Function(ImageSource source)? pickPhoto;

  /// How the last photo scored, for a preview or a test that needs to see the
  /// refusal without taking a photo first. Null in the app: the screen judges
  /// the photo it was handed.
  final CaptureScore? previewScore;

  /// The picture that would be sent, cut down to the numbers. Injectable so a
  /// test can reach the consent step without a real photograph and a working
  /// recogniser; null in the app, which cuts the real picture.
  final Future<Uint8List?> Function(String path)? pictureForAi;

  @override
  State<InBodyCaptureScreen> createState() => _InBodyCaptureScreenState();
}

class _InBodyCaptureScreenState extends State<InBodyCaptureScreen> {
  final ImagePicker _picker = ImagePicker();

  /// How the last photo scored, when it was not good enough to read. Shown as a
  /// question with two ways on: take it again, or read it anyway.
  CaptureScore? _quality;

  late InBodyReader _reader = widget.reader ?? OnDeviceInBodyReader();
  /// Null unless the caller handed one in: a capture screen with no AI
  /// reader asks nothing and sends nothing.
  InBodyAiReader? get _ai => widget.aiReader;

  String? _path;
  Uint8List? _bytes;
  bool _reading = false;

  /// Which of the read's own steps is running, for the member to see.
  InBodyReadStage _stage = InBodyReadStage.idle;
  bool _permissionTrouble = false;
  String _error = '';

  /// Why the read came back with nothing, when it did: the confirm screen says
  /// which of the two readers failed instead of a sentence that covers both.
  InBodyFailure? _emptyRead;

  /// Whether the model was asked and could not answer. Kept beside the reason
  /// rather than inside it: the reason says what the phone's reader did, and
  /// this says that the second reader was not there, which is the sentence a
  /// member needs so he knows the app is not at its best today.
  bool _aiUnavailable = false;

  /// What became of the model on this read, in one sentence, or null when it
  /// did its job. Shown on the confirmation screen even when the phone's own
  /// reader found a few numbers: a form with three of fifteen filled and no
  /// word about why is the screen that made a member ask what went wrong.
  String? _aiNote;

  @override
  void initState() {
    super.initState();
    _quality = widget.previewScore;
    final String? initial = widget.initialPhotoPath;
    if (initial != null) {
      // The path is enough to read from; the picture itself is only for the
      // member to look at, so it loads in the background.
      _path = initial;
      _loadBytes(initial);
    }
  }

  @override
  void dispose() {
    // The model is a device resource; a screen that keeps it open keeps the
    // camera feature's memory for nothing.
    _reader.close();
    widget.aiReader?.close();
    super.dispose();
  }

  Future<void> _loadBytes(String path) async {
    Uint8List? bytes;
    try {
      bytes = await XFile(path).readAsBytes();
    } on Exception {
      bytes = null;
    }
    if (!mounted || _path != path) {
      return;
    }
    setState(() => _bytes = bytes);
  }

  /// Opens our own camera, which keeps the zoom and the focus, and returns the
  /// file it took. Falls back to the system camera app only when our screen
  /// cannot open at all.
  Future<void> _openCamera() async {
    if (_reading) {
      return;
    }
    // A test or a preview hands in its own photo source; the app opens the
    // camera it owns.
    if (widget.pickPhoto != null) {
      await _pick(ImageSource.camera);
      return;
    }
    final String? path = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (_) => const InBodyCameraScreen()),
    );
    if (path == null || !mounted) {
      return;
    }
    await _usePhoto(path);
  }

  Future<void> _pick(ImageSource source) async {
    try {
      String? path;
      final Future<String?> Function(ImageSource)? injected = widget.pickPhoto;
      if (injected != null) {
        path = await injected(source);
      } else {
        // Capped at 2400 pixels wide. A modern camera hands back 12 to 48
        // megapixels, and the reading pipeline then holds six full-size copies
        // of the page at once: on a 48 MP capture that is over a gigabyte
        // before the recogniser runs, and Android kills the app. The reader
        // scales the page to 1800 wide anyway, so 2400 keeps more detail than
        // it uses and costs a third of the memory.
        final XFile? shot = await _picker.pickImage(
          source: source,
          maxWidth: 2400,
          imageQuality: 92,
        );
        path = shot?.path;
      }
      if (path == null) {
        return;
      }
      await _usePhoto(path);
    } on Exception catch (e) {
      if (!mounted) {
        return;
      }
      final bool denied = _looksLikePermissionDenial(e);
      setState(() {
        _permissionTrouble = denied;
        _error = denied
            ? 'التطبيق مش مسموح له يستخدم الكاميرا، فالصورة مش هتتصور. '
                'اسمح بالكاميرا من إعدادات الموبايل، أو اختار الصورة من معرض الصور.'
            : 'مقدرناش نفتح الكاميرا. جرّب تاني، أو اختار الصورة من معرض الصور.';
      });
    }
  }

  /// A photo has arrived, from our camera or from the gallery: judge it, then
  /// read it unless it is not worth reading.
  Future<void> _usePhoto(String path) async {
    if (!mounted) {
      return;
    }
    setState(() {
      _path = path;
      _bytes = null;
      _error = '';
      _permissionTrouble = false;
    });
    await _loadBytes(path);
    // Judge the picture before anything is read from it. A blurred or glared
    // photo reads as "nothing found" later, and by then the sheet is back in
    // his bag. This asks for a better one while he can still take it, and it
    // never blocks him: the verdict is a question with a way past it.
    final CaptureScore score =
        CaptureQuality.judge(await XFile(path).readAsBytes());
    if (!mounted) {
      return;
    }
    if (!score.isGood) {
      setState(() => _quality = score);
      return;
    }
    setState(() => _quality = null);
    // A man who has just photographed his report expects it read. Waiting for
    // a second tap is how "the camera does not read the InBody" happens with a
    // camera that works: he takes the picture, nothing moves, and he puts the
    // phone down.
    await _read();
  }

  /// Whether the platform refused the camera rather than failing some other
  /// way. image_picker goes through the system camera app, and Android refuses
  /// that intent outright when this app declares the camera permission and the
  /// member has not granted it — which is a different sentence from "it broke".
  static bool _looksLikePermissionDenial(Object error) {
    final String text = '$error'.toLowerCase();
    return text.contains('permission') ||
        text.contains('camera_access_denied') ||
        text.contains('securityexception') ||
        text.contains('denied');
  }

  Future<void> _read() async {
    final String? path = _path;
    if (path == null || _reading) {
      return;
    }
    setState(() {
      _reading = true;
      _stage = InBodyReadStage.reading;
      _error = '';
    });

    // The model reads first, and the phone's own reader is what happens when it
    // cannot. That order is the whole decision: the on-device reader has been
    // the primary path and it reads some numbers and misses others, which is a
    // half-filled form the member has to finish by hand. The model is asked
    // first, the picture leaves the phone only after he agrees, and the phone's
    // reader still answers when there is no network, when the model refuses,
    // and when he says no.
    InBodyRead? aiRead;
    // Why the model came up empty, when it did: the server's refusal and a
    // phone that could not reach it are two different sentences.
    InBodyFailure? aiFailure;
    final InBodyAiReader? ai = _ai;
    if (ai != null) {
      final Uint8List? toSend = await _pictureToSend(path);
      if (!mounted) {
        return;
      }
      if (toSend == null) {
        // Nothing that may leave the phone: the on-device reader is the answer,
        // and the consent screen must not promise a send that will not happen.
        debugPrint('InBody AI skipped: the personal block could not be cut');
        _aiNote = 'الذكاء الاصطناعي ماتبعتش: مقدرناش نجهّز الصورة للبعت.';
      } else if (await _askAboutAi()) {
        if (!mounted) {
          return;
        }
        setState(() => _stage = InBodyReadStage.placing);
        final InBodyRead fromModel = await _readWithAi(toSend);
        if (fromModel.values.isNotEmpty) {
          aiRead = fromModel;
        } else {
          aiFailure = fromModel.failure;
          _aiNote = switch (fromModel.failure) {
            InBodyFailure.aiRefused =>
              'الذكاء الاصطناعي اترفض من السيرفر (مش مشكلة نت عندك).',
            InBodyFailure.aiUnreachable =>
              'الذكاء الاصطناعي ما وصلوش من التطبيق.',
            _ => 'الذكاء الاصطناعي رد من غير أرقام مفهومة.',
          };
        }
      }
    }

    InBodyRead read;
    if (aiRead != null) {
      read = aiRead;
    } else {
      // The fallback, and the only path when there is no model at all.
      setState(() => _stage = InBodyReadStage.reading);
      try {
        read = await _reader.read(path, onPass: (ReadPass pass) {
          if (pass == ReadPass.prepared && mounted) {
            setState(() => _stage = InBodyReadStage.secondPass);
          }
        });
        // The reader has finished with the photo; what is left is deciding what
        // its words mean, which is a different wait.
        if (mounted) {
          setState(() => _stage = InBodyReadStage.placing);
        }
        // What the reader returned decides the sentence, not the photo: no text
        // at all and text it could not place are two different failures, and
        // neither of them is "your picture is unclear".
        read = read.withFailure(read.text.trim().isEmpty
            ? InBodyFailure.noTextSeen
            : (read.values.isEmpty
                ? InBodyFailure.nothingPlaced
                : InBodyFailure.none));
      } on Exception catch (e) {
        // The reader did not run. The member is told that in a sentence he can
        // act on; the technical detail stays in the log and off his screen.
        debugPrint('InBody reader failed: $e');
        read = const InBodyRead(
          values: <InBodyField, InBodyValue>{},
          failure: InBodyFailure.recognizerFailed,
        );
      }
    }
    if (!mounted) {
      return;
    }
    // Both readers came up empty: the screen says so in words, and the member
    // types the numbers. There is no silent stop between here and the form.
    if (read.values.isEmpty) {
      _emptyRead = reasonForEmptyRead(read.failure, aiFailure);
      _aiUnavailable = aiFailure != null;
    } else {
      _emptyRead = null;
      // The AI still failed; the numbers on screen are the phone's. The note
      // stays, so a half-filled form says which reader filled it.
      _aiUnavailable = false;
    }
    setState(() => _stage = InBodyReadStage.saving);
    // What the camera saw is kept, so a wrong number can be traced back to it
    // instead of being argued about — but only in a build that carries the
    // debug tools. The text is a member's own sheet, and a build that ships
    // keeps the numbers the member confirmed and not the raw read behind them.
    if (debugTools && read.text.trim().isNotEmpty) {
      await const LastReadStore().save(read.text);
    }
    // The words, their boxes, and how big the picture was. This is the only
    // record of what the phone's own reader saw, and a member can send it back
    // from «حسابي» when a read comes out wrong.
    // Fire and forget: the dump is a diagnostic, and a diagnostic that can
    // delay the numbers is a bug of its own.
    if (debugTools) {
      unawaited(() async {
        try {
          await const LastReadStore().saveDump(await _dumpOf(read, path));
        } catch (_) {
          // A dump that fails is nothing the member needs to hear about.
        }
      }());
    }
    setState(() {
      _reading = false;
      _stage = InBodyReadStage.idle;
    });
    await _openConfirm(read);
  }

  /// The question, and the answer. A dismissed sheet is a no.
  Future<bool> _askAboutAi() async {
    final bool? agreed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (BuildContext _) => const AiConsentScreen()),
    );
    return agreed ?? false;
  }

  /// The picture to send, or null when there is none that may be sent.
  ///
  /// Two steps: the paper is found, straightened and scaled so the model gets
  /// the report and not the room around it; then the block the sheet prints
  /// about the member is located by the words that label it, cut away, and the
  /// cut picture is read again to check nothing personal is left. No block
  /// found, or a cut that would take the numbers with it, means no picture.
  Future<Uint8List?> _pictureToSend(String path) async {
    final Future<Uint8List?> Function(String path)? injected =
        widget.pictureForAi;
    if (injected != null) {
      return injected(path);
    }
    try {
      final Uint8List raw = await XFile(path).readAsBytes();
      final Uint8List bounded = await boundPicture(raw);
      final Uint8List prepared =
          await const DocumentScan().prepare(bounded, cacheKey: path);
      return await const PersonalHeader().forSending(prepared, _reader.rowsOf);
    } catch (e) {
      debugPrint('InBody AI picture step failed: $e');
      return null;
    }
  }

  /// The picture already cut down to the numbers: the model is sent that and
  /// nothing else.
  Future<InBodyRead> _readWithAi(Uint8List bytes) async {
    try {
      return await _ai!.read(bytes);
    } catch (e) {
      // A model that did not answer is the same as a model that found nothing:
      // the member types the numbers, and the screen says which of the two
      // happened when it can tell.
      debugPrint('InBody AI read failed: $e');
      return InBodyRead(
        values: const <InBodyField, InBodyValue>{},
        failure: aiFailureOf(e) ?? InBodyFailure.recognizerFailed,
      );
    }
  }

  /// The last read as JSON: the picture's pixel size, then every word with the
  /// box the reader gave it.
  Future<String> _dumpOf(InBodyRead read, String path) async {
    int width = 0;
    int height = 0;
    try {
      // The header is enough, and reading it cannot hang the flow the way
      // decoding the picture can.
      final Uint8List bytes = await XFile(path).readAsBytes();
      final ({int width, int height}) size = imageSizeOf(bytes);
      width = size.width;
      height = size.height;
    } catch (_) {
      // A picture that cannot be read still has words worth sending.
    }
    final Map<String, Object?> dump = <String, Object?>{
      'photoWidth': width,
      'photoHeight': height,
      'readAt': DateTime.now().toIso8601String(),
      'words': <Map<String, Object?>>[
        for (final TextRow row in read.rows)
          for (final TextWord w in row.words)
            <String, Object?>{
              't': w.text,
              'x': w.box.left.round(),
              'y': w.box.top.round(),
              'w': (w.box.right - w.box.left).round(),
              'h': (w.box.bottom - w.box.top).round(),
            },
      ],
    };
    return jsonEncode(dump);
  }

  /// Always goes on to the confirmation screen, even with nothing read: the
  /// member types what the camera missed rather than being turned away.
  Future<void> _openConfirm(InBodyRead read) async {
    if (!mounted) {
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => InBodyConfirmScreen(
          api: widget.api,
          memberId: widget.memberId,
          read: read,
          photoBytes: _bytes,
          emptyReason: _emptyRead,
          aiUnavailable: _aiUnavailable,
          aiNote: _aiNote,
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
              const ScreenHeader(
                title: 'صوّر تقرير إن بودي',
                subtitle: 'التقرير اللي بيطلع من الجهاز في الجيم',
                premium: true,
              ),
              const SizedBox(height: AppSpace.md),
              // The frame: what the photo should hold.
              AspectRatio(
                aspectRatio: 3 / 4,
                child: Container(
                  decoration: BoxDecoration(
                    color: t.surface,
                    borderRadius: AppRadius.cardAll,
                    border: Border.all(color: t.border),
                    image: _bytes == null
                        ? null
                        : DecorationImage(
                            image: MemoryImage(_bytes!),
                            fit: BoxFit.cover,
                          ),
                  ),
                  alignment: Alignment.center,
                  child: _bytes != null
                      ? null
                      : Stack(
                          children: <Widget>[
                            // The frame the sentence points at: a sheet is
                            // taller than it is wide, and a photo that fills
                            // this is a photo the reader can work with.
                            Positioned.fill(
                              child: Padding(
                                padding: const EdgeInsets.all(18),
                                child: CustomPaint(
                                  key: const Key('inbody-capture-frame'),
                                  painter: _SheetFramePainter(
                                    color: t.borderStrong,
                                    accent: t.action,
                                  ),
                                ),
                              ),
                            ),
                            Center(
                              child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            GymIcon(
                              GymIcons.addPhoto,
                              size: 30,
                              color: t.textMuted,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'صوّر الورقة كاملة جوّه الإطار',
                              key: const Key('inbody-capture-hint'),
                              style: AppText.meta(t, size: 13),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'شمس أو لمبة في ضهرك، مش قصادك. وثبّت إيدك لحظة '
                              'التصوير.',
                              textAlign: TextAlign.center,
                              style: AppText.caption(t, size: 12),
                            ),
                          ],
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              if (_quality != null && !_quality!.isGood) ...<Widget>[
                const SizedBox(height: AppSpace.md),
                SurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        _quality!.verdict == CaptureVerdict.blurry
                            ? 'الصورة مهزوزة شوية'
                            : 'في لمعان على الورقة',
                        key: const Key('inbody-quality-title'),
                        style: AppText.label(t, size: 14),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _quality!.verdict == CaptureVerdict.blurry
                            ? 'ثبّت الموبايل على الورقة، واستنى لحظة قبل ما تدوس.'
                            : 'ابعد عن اللمبة أو الشباك اللي بيعكس على الورقة.',
                        style: AppText.meta(t, size: 13),
                      ),
                      const SizedBox(height: AppSpace.sm),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: AppButton(
                              key: const Key('inbody-quality-retake'),
                              label: 'صوّر تاني',
                              arrow: false,
                              onPressed: _openCamera,
                            ),
                          ),
                          const SizedBox(width: AppSpace.sm),
                          Expanded(
                            child: AppButton(
                              key: const Key('inbody-quality-anyway'),
                              label: 'اقراها زي ما هي',
                              tone: AppButtonTone.outline,
                              arrow: false,
                              onPressed: () {
                                setState(() => _quality = null);
                                _read();
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpace.md),
              Row(
                children: <Widget>[
                  Expanded(
                    child: AppButton(
                      key: const Key('inbody-camera'),
                      label: 'افتح الكاميرا',
                      tone: AppButtonTone.outline,
                      arrow: false,
                      onPressed: _reading ? null : _openCamera,
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: AppButton(
                      key: const Key('inbody-gallery'),
                      label: 'من الصور',
                      tone: AppButtonTone.outline,
                      arrow: false,
                      onPressed: _reading ? null : () => _pick(ImageSource.gallery),
                    ),
                  ),
                ],
              ),
              if (_reading) ...<Widget>[
                const SizedBox(height: AppSpace.md),
                InBodyReadStages(stage: _stage),
              ],
              const SizedBox(height: AppSpace.md),
              AppButton(
                key: const Key('inbody-read'),
                label: _reading ? 'بنقرا الصورة…' : 'اقرا التقرير',
                arrow: false,
                onPressed: _path == null || _reading ? null : _read,
              ),
              const SizedBox(height: AppSpace.sm),
              Text(
                'القراءة بتحصل على تليفونك. الصورة مش بتطلع منه، والقراءة '
                'بتشتغل من غير نت.',
                style: AppText.caption(t, size: 13),
              ),
              if (_error.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpace.sm),
                Text(
                  _error,
                  key: const Key('inbody-capture-error'),
                  style: AppText.meta(t, size: 13).copyWith(color: t.danger),
                ),
                if (_permissionTrouble) ...<Widget>[
                  const SizedBox(height: 6),
                  AppButton(
                    key: const Key('inbody-open-settings'),
                    label: 'افتح إعدادات التطبيق',
                    tone: AppButtonTone.outline,
                    expand: false,
                    arrow: false,
                    onPressed: openAppSettingsPage,
                  ),
                ],
              ],
              const SizedBox(height: AppSpace.md),
              SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'لو الصورة مش واضحة',
                      style: AppText.title(t, size: 13.5),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'تقدر تكمّل وتكتب الأرقام بإيدك. مفيش رقم بيتحفظ من غير '
                      'ما تشوفه.',
                      style: AppText.meta(t, size: 13),
                    ),
                    const SizedBox(height: 8),
                    GestureDetector(
                      key: const Key('inbody-type-manually'),
                      onTap: () => _openConfirm(
                        const InBodyRead(values: <InBodyField, InBodyValue>{}),
                      ),
                      child: Text(
                        'اكتب الأرقام بنفسي',
                        style: AppText.caption(t, size: 13).copyWith(
                          color: t.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A sheet's frame: four corners and a faint outline, so the member can see
/// what the photo should hold. Drawn, not implied.
class _SheetFramePainter extends CustomPainter {
  const _SheetFramePainter({required this.color, required this.accent});

  final Color color;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final RRect outline = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(12),
    );
    canvas.drawRRect(
      outline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = color.withValues(alpha: 0.5),
    );
    const double arm = 22;
    final Paint corner = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = accent;
    void mark(Offset at, double dx, double dy) {
      canvas.drawLine(at, at.translate(arm * dx, 0), corner);
      canvas.drawLine(at, at.translate(0, arm * dy), corner);
    }

    mark(Offset.zero, 1, 1);
    mark(Offset(size.width, 0), -1, 1);
    mark(Offset(0, size.height), 1, -1);
    mark(Offset(size.width, size.height), -1, -1);
  }

  @override
  bool shouldRepaint(_SheetFramePainter old) =>
      old.color != color || old.accent != accent;
}
