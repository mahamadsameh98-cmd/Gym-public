import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/api_client.dart';
import '../../models/library_exercise.dart';
import '../../data/training/session_from_clock.dart';
import '../../data/training/workout_session_store.dart';
import '../../models/training.dart';
import '../../models/workout_session.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import 'exercise_library_screen.dart';
import 'workout_player_clock.dart';

class WorkoutPlayerScreen extends StatefulWidget {
  const WorkoutPlayerScreen(
      {super.key,
      required this.api,
      required this.workout,
      required this.memberId,
      this.sessionStore});
  final ApiClient api;
  final Workout workout;
  final String memberId;

  /// Where the session record goes. Injected so a test can watch it being
  /// written, and so the Firestore version drops in without this screen
  /// changing.
  final WorkoutSessionStore? sessionStore;

  @override
  State<WorkoutPlayerScreen> createState() => _WorkoutPlayerScreenState();
}

class _WorkoutPlayerScreenState extends State<WorkoutPlayerScreen>
    with WidgetsBindingObserver {
  late final _clock = WorkoutPlayerClock(widget.workout.exercises);
  final _cue = AudioPlayer();
  final _watch = Stopwatch();
  final _sessionId = 'workout-${DateTime.now().microsecondsSinceEpoch}';
  late final Future<List<LibraryExercise>> _guides = LibraryExercise.load();
  Timer? _pulse;
  bool _foreground = true;
  bool _stopping = false;
  bool _saving = false;
  bool _saved = false;
  WorkoutResult? _result;

  late final WorkoutSessionStore _sessions =
      widget.sessionStore ?? PrefsWorkoutSessionStore();
  WorkoutSession? _session;

  @override
  void initState() {
    super.initState();
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    unawaited(_openSession());
  }

  /// A session is recorded from the moment he starts, not when he finishes:
  /// that is what makes an interrupted workout resumable and what stops a
  /// half-done one from vanishing.
  Future<void> _openSession() async {
    final WorkoutSession started = await _sessions.start(WorkoutSession(
      id: _sessionId,
      memberId: widget.memberId,
      title: widget.workout.title,
      planId: widget.workout.id,
      startedAt: DateTime.now(),
    ));
    if (!mounted) {
      return;
    }
    setState(() => _session = started);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) {
      _hold(recordElapsed: true);
      unawaited(_silence());
      if (mounted) setState(() {});
    }
  }

  Future<void> _silence() async {
    try {
      await _cue.stop();
    } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hold();
    unawaited(_disposeAudio());
    super.dispose();
  }

  Future<void> _disposeAudio() async {
    try {
      await _cue.dispose();
    } catch (_) {}
  }

  void _hold({bool recordElapsed = false}) {
    if (recordElapsed && _clock.running) {
      final elapsed = _watch.elapsed;
      // Preserve the sub-second part before pausing without changing phases.
      final floor = const Duration(milliseconds: 1);
      if (_clock.remaining > floor) {
        final usable = _clock.remaining - floor;
        _clock.advance(elapsed < usable ? elapsed : usable);
      }
    }
    _clock.running = false;
    _pulse?.cancel();
    _watch.stop();
  }

  void _start() {
    if (!_foreground || _clock.phase == WorkoutPhase.ended || _clock.running)
      return;
    _clock.running = true;
    _watch
      ..reset()
      ..start();
    _pulse?.cancel();
    _pulse = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
    setState(() {});
  }

  Future<void> _buzz() async {
    if (!_foreground || !mounted || ModalRoute.of(context)?.isCurrent != true)
      return;
    unawaited(_haptic());
    try {
      await _cue.play(AssetSource('audio/workout_cue.wav'));
    } catch (_) {
      if (_foreground && mounted) {
        try {
          await SystemSound.play(SystemSoundType.click);
        } catch (_) {}
      }
    }
  }

  Future<void> _haptic() async {
    try {
      await HapticFeedback.vibrate();
    } catch (_) {}
  }

  void _tick() {
    if (!mounted || !_foreground || ModalRoute.of(context)?.isCurrent != true) {
      _hold();
      return;
    }
    final elapsed = _watch.elapsed;
    _watch.reset();
    final switched = _clock.advance(elapsed);
    if (switched) _onBoundary();
    setState(() {});
  }

  void _onBoundary() {
    unawaited(_buzz());
    if (_clock.phase == WorkoutPhase.ended) {
      _hold();
      unawaited(_save());
    }
  }

  Future<void> _save() async {
    _result ??= WorkoutResult(
        id: _sessionId,
        title: widget.workout.title,
        at: DateTime.now(),
        done: _clock.done,
        skipped: _clock.skipped,
        total: _clock.exercises.length,
        finished: _clock.finished,
        workoutId: widget.workout.id);
    if (_saving || _saved) return;
    setState(() {
      _saving = true;
    });
    try {
      await widget.api.saveWorkoutResult(widget.memberId, _result!);
      await _closeSession(_clock.finished);
      if (mounted)
        setState(() {
          _saved = true;
        });
    } catch (_) {
      // Show retry; never claim the result is on disk if it failed.
    } finally {
      if (mounted)
        setState(() {
          _saving = false;
        });
    }
  }

  /// What the session record holds: every exercise the clock counted, with the
  /// sets it prescribed. Weight is absent because this screen does not ask for
  /// one; a set with no weight is a bodyweight set, not a zero.
  Future<void> _closeSession(bool finished) async {
    final WorkoutSession? session = _session;
    if (session == null) {
      return;
    }
    final DateTime now = DateTime.now();
    final WorkoutSession next = sessionFromClock(
      session: session,
      workout: widget.workout,
      doneNames: _clock.done,
      at: now,
    );
    await _sessions.save(next);
    if (finished) {
      await _sessions.finish(widget.memberId, session.id, now);
    } else {
      await _sessions.abandon(widget.memberId, session.id, now);
    }
    final WorkoutSession closed = next.withStatus(
        finished ? SessionStatus.completed : SessionStatus.abandoned, now);
    if (mounted) {
      setState(() => _session = closed);
    }
  }

  Future<void> _stop() async {
    if (_stopping || _clock.phase == WorkoutPhase.ended) return;
    _stopping = true;
    final wasRunning = _clock.running;
    _hold(recordElapsed: true);
    await _silence();
    if (!mounted) return;
    setState(() {});
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
              title: const Text('توقّف التمرين؟'),
              content: const Text(
                  'هنحفظ اللي خلصته كتمرين متوقف. مش هيتحسب كحصة مكتملة.'),
              actions: <Widget>[
                TextButton(
                    onPressed: () => Navigator.of(dialog).pop(false),
                    child: const Text('كمّل')),
                TextButton(
                    onPressed: () => Navigator.of(dialog).pop(true),
                    child: const Text('وقّف')),
              ],
            ));
    _stopping = false;
    if (!mounted) return;
    if (confirmed == true) {
      setState(() {
        _clock.stop();
      });
      await _save();
    } else if (wasRunning) {
      _start();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TokensScope.of(context);
    final current = _clock.current;
    if (current == null)
      return Scaffold(
          backgroundColor: t.background,
          body: const SafeArea(
              child: ScreenHeader(title: 'مفيش تمارين في الحصة دي')));
    final ended = _clock.phase == WorkoutPhase.ended;
    final rest = _clock.phase == WorkoutPhase.rest;
    final duration = _clock.phaseSeconds;
    final fraction = duration == 0
        ? 0.0
        : (_clock.remaining.inMilliseconds / (duration * 1000))
            .clamp(0.0, 1.0)
            .toDouble();
    const pad = EdgeInsets.fromLTRB(16, 0, 16, 10);
    return PopScope(
        canPop: ended && !_saving,
        onPopInvokedWithResult: (popped, _) {
          if (!popped && !ended) unawaited(_stop());
        },
        child: Scaffold(
          backgroundColor: t.background,
          body: SafeArea(
              child: ListView(children: <Widget>[
            ScreenHeader(
                title: ended ? 'ملخص التمرين' : 'التمرين الموقّت',
                subtitle: widget.workout.title),
            if (ended) ...<Widget>[
              Padding(
                  padding: pad,
                  child: SurfaceCard(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                        Text(
                            '${_clock.done.length} من ${_clock.exercises.length} تمرين خلصوا',
                            style: AppText.h2(t)),
                        const SizedBox(height: 8),
                        Text(
                            _clock.finished
                                ? 'وصلت لنهاية الحصة.'
                                : 'وقفت قبل نهاية الحصة.',
                            style: AppText.body(t)),
                        for (final move in _clock.done)
                          Text(move, style: AppText.meta(t)),
                        if (_clock.skipped.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 8),
                          Text(
                              'عدّيت من غير ما تكمّل: ${_clock.skipped.join('، ')}',
                              style: AppText.body(t)),
                        ],
                      ]))),
              Padding(
                  padding: pad,
                  child: _saved
                      ? Text('اتحفظ في سجل التمارين على الجهاز ده.',
                          style: AppText.meta(t))
                      : AppButton(
                          label: 'احفظ في السجل',
                          busy: _saving,
                          onPressed: _save)),
            ] else ...<Widget>[
              Padding(
                  padding: pad,
                  child: SurfaceCard(
                      child: Column(children: <Widget>[
                    Text(rest ? 'راحة بين التمارين' : current.name,
                        textAlign: TextAlign.center,
                        style: AppText.h1(t, size: 26)),
                    const SizedBox(height: 6),
                    Text(
                        'تمرين ${_clock.index + 1} من ${_clock.exercises.length}',
                        style: AppText.meta(t)),
                    const SizedBox(height: 20),
                    SizedBox.square(
                        dimension: math.min(
                            MediaQuery.sizeOf(context).width * 0.52, 216),
                        child: Stack(
                            alignment: Alignment.center,
                            children: <Widget>[
                              Positioned.fill(
                                  child: CircularProgressIndicator(
                                      value: fraction,
                                      strokeWidth: 8,
                                      backgroundColor: t.surfaceAlt,
                                      color: t.action)),
                              Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Text('${_clock.seconds}',
                                        style: AppText.h1(t, size: 68)),
                                    Text('ثانية', style: AppText.meta(t)),
                                  ]),
                            ])),
                  ]))),
              Padding(
                  padding: pad,
                  child: SurfaceCard(
                      child: Text(
                          _clock.next == null
                              ? 'آخر تمرين في الحصة'
                              : 'اللي بعده: ${_clock.next!.name}',
                          style: AppText.body(t)))),
              if (!rest)
                Padding(
                    padding: pad,
                    child: FutureBuilder<List<LibraryExercise>>(
                      future: _guides,
                      builder: (context, snap) {
                        final moves = snap.data
                            ?.where((move) => move.id == current.libraryId);
                        final guide = moves?.firstOrNull;
                        if (guide == null) return const SizedBox.shrink();
                        return SurfaceCard(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                              Text('تعمله إزاي؟',
                                  style: AppText.h2(t, size: 16)),
                              for (final step in guide.steps)
                                Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Text(step, style: AppText.body(t))),
                            ]));
                      },
                    )),
            ],
          ])),
          bottomNavigationBar: ended
              ? null
              : SafeArea(
                  top: false,
                  child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            AppButton(
                                label: _clock.running
                                    ? 'وقّف مؤقت'
                                    : (_clock.seconds == duration
                                        ? 'ابدأ'
                                        : 'كمّل'),
                                arrow: false,
                                onPressed: _clock.running
                                    ? () {
                                        _hold(recordElapsed: true);
                                        unawaited(_silence());
                                        setState(() {});
                                      }
                                    : _start),
                            const SizedBox(height: 6),
                            Row(children: <Widget>[
                              Expanded(
                                  child: AppButton(
                                      label: 'ارجع',
                                      arrow: false,
                                      height: 42,
                                      tone: AppButtonTone.ghost,
                                      onPressed: () {
                                        if (_clock.back()) {
                                          _watch.reset();
                                          _onBoundary();
                                          setState(() {});
                                        }
                                      })),
                              const SizedBox(width: 5),
                              Expanded(
                                  child: AppButton(
                                      label: 'عدّي',
                                      arrow: false,
                                      height: 42,
                                      tone: AppButtonTone.ghost,
                                      onPressed: () {
                                        if (_clock.skip()) {
                                          _watch.reset();
                                          _onBoundary();
                                          setState(() {});
                                        }
                                      })),
                              const SizedBox(width: 5),
                              Expanded(
                                  child: AppButton(
                                      label: 'إنهاء',
                                      arrow: false,
                                      height: 42,
                                      tone: AppButtonTone.destructive,
                                      onPressed: _stop)),
                            ]),
                          ]))),
        ));
  }
}
