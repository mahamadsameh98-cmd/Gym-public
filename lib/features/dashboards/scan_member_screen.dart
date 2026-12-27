// The gym's scan: the moment a member becomes a member of this gym.
//
// The camera reads the member's own code. The code is not a key to his record:
// the scan writes a request that only he can accept, on his own device. This
// screen is the gym's side of that exchange, and it says so at every step
// rather than pretending a scan has identified anybody.
//
// The scanner is injected so the flow can be driven without a camera, which is
// how the tests and the emulator run it.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../data/ledger/member_ledger_repository.dart';
import 'scan_camera_state.dart';
import '../../models/plan.dart';
import '../../util/format.dart';
import '../../data/ledger/provider_links_repository.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

/// What a scan attempt produced.
///
/// `notReady` is its own outcome on purpose. The barcode reader downloads its
/// model the first time a gym uses it, and until that finishes the camera
/// returns nothing at all. Calling that «مفيش تطابق» would blame the member's
/// code for a download that has not finished, so the two are separate states
/// and the screen words them differently.
enum ScanStatus { scanned, cancelled, notReady, failed }

class ScanOutcome {
  const ScanOutcome.scanned(String this.code) : status = ScanStatus.scanned;
  const ScanOutcome.cancelled()
      : status = ScanStatus.cancelled,
        code = null;
  const ScanOutcome.notReady()
      : status = ScanStatus.notReady,
        code = null;
  const ScanOutcome.failed()
      : status = ScanStatus.failed,
        code = null;

  final ScanStatus status;
  final String? code;
}

/// Where a code comes from. The app hands in the camera; a test hands in an
/// outcome, and the screen does not know the difference.
typedef MemberCodeSource = Future<ScanOutcome> Function(BuildContext context);

enum _Step { ready, preparing, waiting, linked, failed }

class ScanMemberScreen extends StatefulWidget {
  const ScanMemberScreen({
    super.key,
    required this.providerId,
    required this.providerName,
    required this.links,
    this.ledger,
    this.plans,
    this.codeSource,
    this.branchActivatedUntil,
    this.pollEvery = const Duration(seconds: 3),
  });

  final String providerId;

  /// Sent with the request so the member sees who is asking: he cannot read the
  /// provider's own record, and «مقدم خدمة» is not an answer.
  final String providerName;
  final ProviderLinksApi links;

  /// Used once the member has confirmed, to write what the gym is opening for
  /// him. Null while the screen is only asked who this is.
  final MemberLedgerApi? ledger;

  /// What this gym sells today, priced. The screen never invents a price: the
  /// membership it writes carries the plan and the number the gym already set.
  final Future<List<PlanOffer>> Function()? plans;
  final MemberCodeSource? codeSource;

  /// When the platform activated this branch. A gym whose branch has lapsed can
  /// still look at the screen, but it cannot open a membership: that is what
  /// paying the platform buys.
  final Future<DateTime?>? branchActivatedUntil;

  /// How often the screen asks whether the member has accepted. Three seconds
  /// is a man standing at a desk waiting, not a poll of the whole collection:
  /// it reads one document.
  final Duration pollEvery;

  @override
  State<ScanMemberScreen> createState() => _ScanMemberScreenState();
}

class _ScanMemberScreenState extends State<ScanMemberScreen> {
  _Step _step = _Step.ready;
  ProviderLink? _link;
  String _message = '';
  String _opened = '';
  String _visitNote = '';
  Timer? _poll;

  /// The membership this member already has at this gym, if any. The document
  /// is keyed by his uid, so opening another one over it would replace his
  /// dates: a scan of an existing member is a check-in, not a new sale.
  MembershipRecord? _existing;

  /// The code typed by hand, for a phone whose reader cannot see it. A code is
  /// a code: the reader failing is a reason to type it, not to turn the member
  /// away at the desk.
  final TextEditingController _manual = TextEditingController();

  /// The code this desk is waiting on, so the request can be sent again.
  String _waitingOn = '';

  /// True once the wait has gone on long enough to say something about it.
  /// A member standing at the desk while the screen says «مستنيين» and nothing
  /// else is a man who will be told "the app doesn't work".
  bool _stalled = false;
  Timer? _stallTimer;

  @override
  void dispose() {
    _poll?.cancel();
    _stallTimer?.cancel();
    _manual.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final MemberCodeSource source = widget.codeSource ?? _camera;
    final ScanOutcome outcome = await source(context);
    if (!mounted) {
      return;
    }
    switch (outcome.status) {
      case ScanStatus.cancelled:
        return;
      case ScanStatus.notReady:
        setState(() {
          _step = _Step.preparing;
          _message = '';
        });
        return;
      case ScanStatus.failed:
        setState(() {
          _step = _Step.failed;
          _message = 'قارئ الأكواد ماشتغلش. جرّب تاني.';
        });
        return;
      case ScanStatus.scanned:
        break;
    }
    final String? code = outcome.code;
    if (code == null || code.trim().isEmpty) {
      return;
    }
    await _startLink(code);
  }

  /// One path for a code, however it arrived.
  Future<void> _startLink(String code) async {
    final String trimmed = code.trim();
    if (trimmed.isEmpty) {
      return;
    }
    setState(() {
      _step = _Step.waiting;
      _message = '';
      _opened = '';
      _visitNote = '';
      _existing = null;
      _waitingOn = trimmed;
      _stalled = false;
    });
    _stallTimer?.cancel();
    _stallTimer = Timer(const Duration(seconds: 45), () {
      if (mounted && _step == _Step.waiting) {
        setState(() => _stalled = true);
      }
    });
    try {
      final ProviderLink link =
          await widget.links.requestLink(
              providerId: widget.providerId,
              providerName: widget.providerName,
              scannedCode: trimmed);
      if (!mounted) {
        return;
      }
      setState(() => _link = link);
      _poll?.cancel();
      _poll = Timer.periodic(widget.pollEvery, (Timer t) => _check());
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _step = _Step.failed;
        _message = 'مقدرناش نبعت الطلب. جرّب تاني.';
      });
    }
  }

  Future<void> _check() async {
    final ProviderLink? link = _link;
    if (link == null) {
      return;
    }
    try {
      final ProviderLink? confirmed = await widget.links
          .confirmedLink(providerId: widget.providerId, codeHash: link.codeHash);
      if (!mounted) {
        return;
      }
      if (confirmed != null) {
        _poll?.cancel();
        _stallTimer?.cancel();
        setState(() {
          _link = confirmed;
          _step = _Step.linked;
          _stalled = false;
        });
        await _loadExisting(confirmed);
      }
    } catch (_) {
      // A failed poll is not a failed scan: the request is already written and
      // the next poll asks again.
    }
  }

  /// What he already has at this gym, read once he has confirmed. A member who
  /// is already subscribed is at the desk to train, not to buy the same
  /// membership again.
  Future<void> _loadExisting(ProviderLink confirmed) async {
    final MemberLedgerApi? ledger = widget.ledger;
    final String? uid = confirmed.memberId;
    if (ledger == null || uid == null || uid.isEmpty) {
      return;
    }
    MembershipRecord? found;
    try {
      found = await ledger.membership(uid);
    } catch (_) {
      // An unreadable record is not a member without one: the scan goes on and
      // the gym can open a membership as it always could.
      found = null;
    }
    if (!mounted) {
      return;
    }
    setState(() => _existing =
        found != null && found.gymId == widget.providerId && found.active
            ? found
            : null);
  }

  /// A check-in for a member who is already subscribed here.
  Future<void> _recordVisit(MembershipRecord m) async {
    final MemberLedgerApi? ledger = widget.ledger;
    if (ledger == null) {
      return;
    }
    try {
      await ledger.recordVisit(VisitRecord(
        id: '',
        memberId: m.memberId,
        gymId: m.gymId,
        at: DateTime.now().toUtc(),
        minutes: 0,
      ));
      if (!mounted) {
        return;
      }
      setState(() => _visitNote = 'اتسجّل دخول العضو.');
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _visitNote = 'الدخول ماسجّلش. جرّب تاني.');
    }
  }

  /// The gym picks the plan it is selling him and the membership is written
  /// against the uid the scan produced. No price is typed here: the offers come
  /// from the gym's own plans.
  Future<void> _openMembership() async {
    final ProviderLink? link = _link;
    final MemberLedgerApi? ledger = widget.ledger;
    final Future<List<PlanOffer>> Function()? loader = widget.plans;
    if (link == null || link.memberId == null || ledger == null || loader == null) {
      return;
    }
    final List<PlanOffer> offers = await loader();
    if (!mounted) {
      return;
    }
    if (offers.isEmpty) {
      setState(() => _message = 'الجيم لسه محددش أسعاره، فمفيش خطة نفتحها.');
      return;
    }
    final PlanOffer? picked = await showModalBottomSheet<PlanOffer>(
      context: context,
      backgroundColor: TokensScope.of(context).elevated,
      builder: (BuildContext context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
              child: Text('افتح اشتراك بإيه؟',
                  style: AppText.title(TokensScope.of(context), size: 16)),
            ),
            for (final PlanOffer o in offers)
              ListTile(
                key: Key('scan-plan-${o.plan.id}'),
                title: Text(o.plan.name),
                subtitle: Text(o.plan.durationLabel),
                trailing: Text('${o.price} جنيه'),
                onTap: () => Navigator.of(context).pop(o),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) {
      return;
    }
    final DateTime now = DateTime.now().toUtc();
    try {
      await ledger.openMembership(MembershipRecord(
        memberId: link.memberId!,
        gymId: widget.providerId,
        gymName: widget.providerName,
        planName: picked.plan.name,
        status: 'شغال',
        startedAt: now,
        endsAt: now.add(Duration(days: picked.plan.days)),
        priceEgp: picked.price,
      ));
      if (!mounted) {
        return;
      }
      setState(() => _opened =
          'اتفتح للعضو ${picked.plan.name} لحد ${picked.plan.durationLabel}.');
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _message = 'الاشتراك مفتحش. جرّب تاني.');
    }
  }

  Future<ScanOutcome> _camera(BuildContext context) async {
    final ScanOutcome? outcome =
        await Navigator.of(context).push<ScanOutcome>(MaterialPageRoute<ScanOutcome>(
      fullscreenDialog: true,
      builder: (BuildContext context) => const _CameraSheet(),
    ));
    return outcome ?? const ScanOutcome.cancelled();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            const ScreenHeader(
              title: 'امسح كود العضو',
              subtitle: 'الكود مش بيفتح حاجة لوحده: العضو هو اللي بيوافق',
            ),
            if (widget.branchActivatedUntil != null)
              FutureBuilder<DateTime?>(
                future: widget.branchActivatedUntil,
                builder: (BuildContext context,
                    AsyncSnapshot<DateTime?> snap) {
                  final DateTime? until = snap.data;
                  final bool active =
                      until != null && until.isAfter(DateTime.now().toUtc());
                  if (snap.connectionState != ConnectionState.done || active) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(
                        AppSpace.lg, 0, AppSpace.lg, AppSpace.md),
                    child: SurfaceCard(
                      child: Text(
                        'فرع الجيم مش مفعّل عندنا. المسح شغال، بس فتح الاشتراكات '
                        'بيحتاج الفرع يكون مفعّل. كلّم صاحب المنصة.',
                        key: const Key('scan-branch-inactive'),
                        style: AppText.body(t, size: 13)
                            .copyWith(color: t.danger),
                      ),
                    ),
                  );
                },
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(_stepTitle, style: AppText.title(t, size: 15)),
                    const SizedBox(height: 6),
                    Text(
                      _stepBody,
                      key: const Key('scan-body'),
                      style: AppText.body(t, size: 13),
                    ),
                    if (_message.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(_message,
                          style: AppText.meta(t, size: 13)
                              .copyWith(color: t.danger)),
                    ],
                    const SizedBox(height: 12),
                    if (_step == _Step.ready ||
                        _step == _Step.failed ||
                        _step == _Step.preparing) ...<Widget>[
                      AppButton(
                        label: 'افتح الكاميرا',
                        onPressed: _scan,
                        arrow: false,
                      ),
                      const SizedBox(height: 8),
                      // The fallback that keeps the desk moving when the phone
                      // cannot read: the reader's model comes from Play
                      // Services, and a phone without it will never see a code.
                      TextField(
                        key: const Key('scan-manual-code'),
                        controller: _manual,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: 'أو اكتب كود العضو',
                          hintText: 'GR-1234-01',
                          isDense: true,
                        ),
                        onSubmitted: (String v) => _startLink(v),
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        key: const Key('scan-manual-submit'),
                        onPressed: () => _startLink(_manual.text),
                        child: Text('كمّل بالكود',
                            style: AppText.label(t, size: 13)),
                      ),
                    ],
                    if (_step == _Step.waiting) ...<Widget>[
                      if (_stalled) ...<Widget>[
                        Text(
                          'العضو لسه ما ردّش. خليه يفتح التطبيق ويقبل الطلب، '
                          'أو ابعتله الطلب تاني.',
                          key: const Key('scan-waiting-stalled'),
                          style: AppText.body(t, size: 13),
                        ),
                        const SizedBox(height: 8),
                        AppButton(
                          key: const Key('scan-resend'),
                          label: 'ابعت الطلب تاني',
                          tone: AppButtonTone.outline,
                          arrow: false,
                          onPressed: () => _startLink(_waitingOn),
                        ),
                        const SizedBox(height: 6),
                      ],
                      AppButton(
                        label: 'دوّر تاني',
                        tone: AppButtonTone.outline,
                        onPressed: _check,
                        arrow: false,
                      ),
                    ],
                    if (_step == _Step.linked) ...<Widget>[
                      Row(
                        children: <Widget>[
                          GymIcon(GymIcons.check,
                              size: 18, color: t.action),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'العضو وافق. بقى مربوط بالجيم ده.',
                              key: const Key('scan-linked'),
                              style: AppText.body(t, size: 13),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // He already pays this gym: a check-in, and the sale is
                      // offered under it rather than instead of it.
                      if (_existing != null) ...<Widget>[
                        Text(
                          'عنده اشتراك شغال لحد '
                          '${fullDate(_existing!.endsAt)}.',
                          key: const Key('scan-existing-membership'),
                          style: AppText.body(t, size: 13),
                        ),
                        const SizedBox(height: 8),
                        AppButton(
                          key: const Key('scan-record-visit'),
                          label: 'سجّل زيارة',
                          onPressed: () => _recordVisit(_existing!),
                          arrow: false,
                        ),
                        if (_visitNote.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 6),
                          Text(
                            _visitNote,
                            key: const Key('scan-visit-note'),
                            style: AppText.body(t, size: 13),
                          ),
                        ],
                        const SizedBox(height: 6),
                        TextButton(
                          key: const Key('scan-renew-instead'),
                          onPressed:
                              widget.ledger == null ? null : _openMembership,
                          child: Text('افتح اشتراك جديد بدل ده',
                              style: AppText.meta(t, size: 13)),
                        ),
                      ] else if (_opened.isEmpty)
                        AppButton(
                          key: const Key('scan-open-membership'),
                          label: 'افتح اشتراك للعضو',
                          onPressed: widget.ledger == null ? null : _openMembership,
                          arrow: false,
                        )
                      else
                        Text(
                          _opened,
                          key: const Key('scan-membership-opened'),
                          style: AppText.body(t, size: 13),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String get _stepTitle {
    switch (_step) {
      case _Step.ready:
        return 'ابدأ بالكاميرا';
      case _Step.waiting:
        return 'مستنيين موافقة العضو';
      case _Step.linked:
        return 'العضو وافق';
      case _Step.failed:
        return 'الطلب مبعتش';
      case _Step.preparing:
        return 'الكاميرا مفتحتش';
    }
  }

  String get _stepBody {
    switch (_step) {
      case _Step.ready:
        return 'الكاميرا بتقرا كود العضو، وإحنا بنبعتله طلب على تطبيقه. '
            'مش بنعرف مين هو غير لما هو يقبل.';
      case _Step.waiting:
        return 'بعتنا طلب للعضو يظهر على تطبيقه. أول ما يقبل، هيظهر هنا. '
            'لو مش معاه التطبيق دلوقتي، سيب الشاشة مفتوحة.';
      case _Step.linked:
        return 'ده العضو اللي مسحت كوده، وهو وافق. تقدر تفتحله اشتراك.';
      case _Step.failed:
        return 'الطلب مابعتش. اتأكد من الشبكة وجرّب تاني.';
      case _Step.preparing:
        return 'التطبيق جرّب يفتح الكاميرا ومعرفش. سيب ثانية وجرّب تاني. '
            'ولو الكاميرا مقفولة للتطبيق من إعدادات الموبايل، اسمح بيها الأول — '
            'كود العضو سليم.';
    }
  }
}

/// The camera, as a sheet that returns what happened.
///
/// With the unbundled reader, the barcode model downloads the first time a gym
/// scans. Until it lands the preview can be perfectly black and every frame
/// returns nothing, so this sheet never says «مفيش تطابق»: it says it is
/// getting ready, and after a while it hands the not-ready state back to the
/// screen, which explains it and offers a retry.
class _CameraSheet extends StatefulWidget {
  const _CameraSheet();

  @override
  State<_CameraSheet> createState() => _CameraSheetState();
}

class _CameraSheetState extends State<_CameraSheet> {
  // `noDuplicates` asks the reader for every frame instead of throttling to one
  // every 250ms: a code held up for a second should be read on the first frames,
  // not on whichever frame the throttle happens to allow.
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  Timer? _hintTimer;
  Timer? _startupTimer;
  bool _handled = false;
  bool _hint = false;
  bool _settingsRefused = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onState);
    _hintTimer = Timer(kScanHintAfter, () {
      if (mounted && !_handled) {
        setState(() => _hint = true);
      }
    });
    // Only a camera that never came up is given up on. A camera that is running
    // stays open however long the man takes: closing it was what made a working
    // camera look broken after twenty-five seconds of holding a code steady.
    _startupTimer = Timer(kScanCameraStartupLimit, () {
      if (!mounted || _handled) {
        return;
      }
      final MobileScannerState state = _controller.value;
      if (!state.isInitialized && state.error == null) {
        _handled = true;
        Navigator.of(context).pop(const ScanOutcome.notReady());
      }
    });
  }

  void _onState() {
    if (!mounted || _handled) {
      return;
    }
    final Object? error = _controller.value.error;
    if (error != _error) {
      setState(() {
        _error = error;
        _settingsRefused = false;
      });
    }
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    _startupTimer?.cancel();
    _controller.removeListener(_onState);
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) {
      return;
    }
    for (final Barcode b in capture.barcodes) {
      final String? value = b.rawValue;
      if (value != null && value.trim().isNotEmpty) {
        _handled = true;
        Navigator.of(context).pop(ScanOutcome.scanned(value.trim()));
        return;
      }
    }
  }

  Future<void> _retry() async {
    setState(() {
      _error = null;
      _hint = false;
      _settingsRefused = false;
    });
    _hintTimer?.cancel();
    _hintTimer = Timer(kScanHintAfter, () {
      if (mounted && !_handled) {
        setState(() => _hint = true);
      }
    });
    try {
      await _controller.start();
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _error = e);
    }
  }

  Future<void> _openSettings() async {
    final bool opened = await openAppSettingsPage();
    if (!mounted) {
      return;
    }
    if (!opened) {
      setState(() => _settingsRefused = true);
    }
  }

  Future<void> _toggleTorch() async {
    try {
      await _controller.toggleTorch();
    } catch (_) {
      // A phone without a flash simply does not change state here.
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final ScanCameraView view =
        scanCameraView(error: _error, hintShown: _hint);
    final TorchState torch = _controller.value.torchState;
    final bool torchAvailable = torch != TorchState.unavailable;
    final bool torchOn = torch == TorchState.on;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('كود العضو', style: AppText.label(t, size: 14)),
        actions: <Widget>[
          if (torchAvailable && !view.hasTrouble)
            IconButton(
              key: const Key('scan-torch'),
              tooltip: torchOn ? 'اقفل الكشاف' : 'شغّل الكشاف',
              icon: Icon(torchOn ? Icons.flashlight_on : Icons.flashlight_off),
              onPressed: _toggleTorch,
            ),
        ],
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () {
            _handled = true;
            Navigator.of(context).pop(const ScanOutcome.cancelled());
          },
        ),
      ),
      body: Stack(
        children: <Widget>[
          MobileScanner(controller: _controller, onDetect: _onDetect),
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (view.hint != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      view.hint!,
                      key: const Key('scan-preparing'),
                      textAlign: TextAlign.center,
                      style: AppText.body(t, size: 13)
                          .copyWith(color: Colors.white),
                    ),
                  ),
                if (view.hasTrouble) ...<Widget>[
                  Text(
                    view.title!,
                    key: const Key('scan-camera-error'),
                    textAlign: TextAlign.center,
                    style: AppText.body(t, size: 13)
                        .copyWith(color: Colors.white),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    view.body!,
                    textAlign: TextAlign.center,
                    style: AppText.body(t, size: 12)
                        .copyWith(color: Colors.white70),
                  ),
                  const SizedBox(height: 8),
                  if (view.showSettings)
                    AppButton(
                      label: 'افتح إعدادات التطبيق',
                      key: const Key('scan-open-settings'),
                      arrow: false,
                      onPressed: _openSettings,
                    ),
                  if (view.showSettings && _settingsRefused)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        'مقدرتش أفتح الإعدادات من هنا: افتحها بنفسك، '
                        'وبعدين التطبيقات ← Forma Radar ← الأذونات ← الكاميرا.',
                        key: const Key('scan-settings-manual'),
                        textAlign: TextAlign.center,
                        style: AppText.body(t, size: 12)
                            .copyWith(color: Colors.white70),
                      ),
                    ),
                  if (view.showRetry)
                    AppButton(
                      label: 'شغّل الكاميرا تاني',
                      arrow: false,
                      onPressed: _retry,
                    ),
                ],
                if (!view.hasTrouble) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(
                    'وجّه الكاميرا على الكود اللي على شاشة العضو.',
                    textAlign: TextAlign.center,
                    style: AppText.body(t, size: 13)
                        .copyWith(color: Colors.white),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
