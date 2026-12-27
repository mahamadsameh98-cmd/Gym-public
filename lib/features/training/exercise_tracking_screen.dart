import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/exercise_catalog.dart';
import '../../models/member.dart';
import '../../models/training.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/progress.dart';
import '../../data/entitlements/entitlements.dart';
import '../../widgets/entitlement_gate.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../progress/exercise_art.dart';

/// Logging a session, one set at a time.
///
/// The screen owns the interaction: a big ring for the whole workout, the
/// movement in front of the member, one button per finished set, and a rest
/// countdown between them. Every logged set goes through [ApiClient], so the
/// same call would hit a server later.
class ExerciseTrackingScreen extends StatefulWidget {
  const ExerciseTrackingScreen({
    super.key,
    required this.api,
    required this.workout,
  });

  final ApiClient api;
  final Workout workout;

  @override
  State<ExerciseTrackingScreen> createState() => _ExerciseTrackingScreenState();
}

class _ExerciseTrackingScreenState extends State<ExerciseTrackingScreen> {
  late Workout _workout = widget.workout;
  bool _busy = false;
  int _rest = 0;

  /// A finished session is a record, not just a screen that says well done.
  /// Logging the last set here used to leave nothing behind: the home flow
  /// ended on «خلّصت التمرين» and «تقدّمي» never heard about it.
  bool _savingResult = false;
  bool _savedResult = false;
  String? _saveFailed;
  Timer? _timer;

  /// The library record for each exercise in this session, so the movement has
  /// a picture and not only a name. Loaded once; a missing record is a missing
  /// picture, not an error on the screen.
  Map<String, CatalogExercise> _library = const <String, CatalogExercise>{};

  @override
  void initState() {
    super.initState();
    unawaited(_loadLibrary());
  }

  Future<void> _loadLibrary() async {
    try {
      final List<CatalogExercise> all = await CatalogExercise.loadAll();
      if (!mounted) return;
      setState(() {
        _library = <String, CatalogExercise>{
          for (final CatalogExercise e in all) _key(e.nameEn): e,
        };
      });
    } catch (_) {
      // No library on this build: the screen still logs sets.
    }
  }

  /// The library writes names its own way ("Push-Up", "Chin Up"); the workout
  /// data writes them another. Compare without case, spaces or punctuation.
  static String _key(String raw) =>
      raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  CatalogExercise? get _currentLibrary {
    final String? id = _current?.libraryId;
    if (id == null) return null;
    return _library[_key(id)];
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Exercise? get _current {
    for (final Exercise e in _workout.exercises) {
      if (!e.isDone) {
        return e;
      }
    }
    return null;
  }

  Future<void> _logSet() async {
    final Exercise? exercise = _current;
    if (exercise == null || _busy) {
      return;
    }
    setState(() => _busy = true);
    final Workout next = await widget.api.logSet(
      workoutId: _workout.id,
      exerciseId: exercise.id,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _workout = next;
      _busy = false;
      _rest = exercise.restSeconds;
    });
    _startRest();
    if (_current == null) {
      await _saveCompletion();
    }
  }

  /// Writes the session once, with the day it was finished.
  Future<void> _saveCompletion() async {
    if (_savingResult || _savedResult) {
      return;
    }
    _savingResult = true;
    _saveFailed = null;
    try {
      final Member member = await widget.api.currentMember();
      await widget.api.saveWorkoutResult(
        member.id,
        WorkoutResult(
          id: 'tracking-${_workout.id}-${DateTime.now().millisecondsSinceEpoch}',
          title: _workout.title,
          at: DateTime.now(),
          done: <String>[
            for (final Exercise e in _workout.exercises)
              if (e.isDone) e.id,
          ],
          skipped: <String>[],
          total: _workout.exercises.length,
          finished: true,
        ),
      );
      _savedResult = true;
    } catch (_) {
      // Never claim it is saved when the write failed: the card says so and
      // offers the write again.
      _saveFailed = 'التمرين ما اتسجلش. جرّب تحفظه تاني.';
    } finally {
      _savingResult = false;
      if (mounted) {
        setState(() {});
      }
    }
  }

  void _startRest() {
    _timer?.cancel();
    if (_rest <= 0) {
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _rest--;
        if (_rest <= 0) {
          timer.cancel();
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    // Part of the tracking layer, which is premium: the screen still renders,
    // marked, and says what premium adds instead of disappearing.
    return EntitlementGate(
      api: widget.api,
      feature: Feature.setLogging,
      builder: (BuildContext _) => _body(context),
    );
  }

  Widget _body(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final Exercise? current = _current;
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            ScreenHeader(
              premium: true,
              title: 'التمرين',
              subtitle: _workout.title,
              trailing: Text(
                '${_workout.doneSets} من ${_workout.totalSets}',
                style: AppText.caption(t, size: 13).copyWith(
                  color: t.action,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            // The movement itself, drawn: the library picture for the exercise
            // he is on, with the library's own name under it. Before this the
            // screen showed the name and nothing else.
            if (_currentLibrary?.image != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg,
                  AppSpace.md,
                  AppSpace.lg,
                  0,
                ),
                child: SurfaceCard(
                  key: const Key('exercise-art'),
                  child: Row(
                    children: <Widget>[
                      ExerciseArt(
                        frames: _currentLibrary!.frames.isEmpty
                            ? <String>[
                                if (_currentLibrary!.image != null)
                                  _currentLibrary!.image!
                              ]
                            : _currentLibrary!.frames,
                        size: 120,
                        keyPrefix: 'tracking-art',
                      ),
                      const SizedBox(width: AppSpace.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              _currentLibrary!.name,
                              style: AppText.label(t, size: 14),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _currentLibrary!.nameEn,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.caption(t, size: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            // Before the first set there is no progress worth a ring: the
            // current exercise leads, and the ring only appears, small, once
            // there is something to show.
            if (_workout.progress > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg,
                  AppSpace.md,
                  AppSpace.lg,
                  0,
                ),
                child: Row(
                  children: <Widget>[
                    ProgressRing(
                      value: _workout.progress,
                      size: 46,
                      stroke: 5,
                      label: '',
                    ),
                    const SizedBox(width: AppSpace.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '${_workout.doneSets} من ${_workout.totalSets} مجموعة',
                            style: AppText.label(t, size: 13),
                          ),
                          const SizedBox(height: 6),
                          ProgressBar(value: _workout.progress, height: 6),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            if (current == null)
              Padding(
                padding: const EdgeInsets.all(AppSpace.xl),
                child: SurfaceCard(
                  gradient: true,
                  padding: const EdgeInsets.all(AppSpace.xl),
                  child: Column(
                    children: <Widget>[
                      const GymIcon(
                        GymIcons.check,
                        size: 40,
                        color: Colors.white,
                        strokeWidth: 2.2,
                      ),
                      const SizedBox(height: AppSpace.md),
                      Text(
                        'خلّصت التمرين',
                        style: AppText.h2(t, size: 20)
                            .copyWith(color: Colors.white),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_workout.totalSets} مجموعة · ${_workout.kcal} سعرة',
                        style: AppText.caption(t).copyWith(
                          color: t.onBannerMuted,
                        ),
                      ),
                      const SizedBox(height: AppSpace.sm),
                      if (_savedResult)
                        Text(
                          'اتسجل في «تقدّمي» بتاريخ النهارده.',
                          textAlign: TextAlign.center,
                          style: AppText.caption(t).copyWith(
                            color: t.onBannerMuted,
                          ),
                        )
                      else if (_saveFailed != null) ...<Widget>[
                        Text(
                          _saveFailed!,
                          textAlign: TextAlign.center,
                          style: AppText.caption(t).copyWith(
                            color: t.onBannerMuted,
                          ),
                        ),
                        const SizedBox(height: AppSpace.sm),
                        AppButton(
                          label: 'احفظ التمرين',
                          expand: false,
                          onPressed: _savingResult ? null : _saveCompletion,
                        ),
                      ]
                      else
                        Text(
                          'بنسجّله في «تقدّمي»...',
                          style: AppText.caption(t).copyWith(
                            color: t.onBannerMuted,
                          ),
                        ),
                    ],
                  ),
                ),
              )
            else ...<Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                child: SurfaceCard(
                  padding: const EdgeInsets.all(AppSpace.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Text('التمرين الحالي',
                              style: AppText.overline(t, size: 12)),
                          const Spacer(),
                          if (_rest > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: t.actionSoft,
                                borderRadius: AppRadius.pillAll,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  GymIcon(GymIcons.clock,
                                      size: 12,
                                      color: t.isDark
                                          ? const Color(0xFF6FD3A8)
                                          : t.action),
                                  const SizedBox(width: 4),
                                  Text(
                                    'راحة $_rest ث',
                                    style:
                                        AppText.caption(t, size: 13).copyWith(
                                      color: t.isDark
                                          ? const Color(0xFF6FD3A8)
                                          : t.action,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.sm),
                      Text(current.name, style: AppText.h1(t, size: 26)),
                      const SizedBox(height: 4),
                      Text(
                        // A timed exercise has no reps to count: it says its
                        // seconds instead of claiming one repetition.
                        current.reps <= 0
                            ? 'المجموعة ${current.doneSets + 1} من ${current.sets} · ${current.durationSeconds} ثانية'
                            : 'المجموعة ${current.doneSets + 1} من ${current.sets} · ${current.reps} تكرار',
                        style: AppText.caption(t, size: 13),
                      ),
                      const SizedBox(height: AppSpace.lg),
                      AppButton(
                        label: _busy ? 'بيتسجل...' : 'خلصت المجموعة',
                        busy: _busy,
                        onPressed: _busy ? null : _logSet,
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SectionHeader(title: 'كل التمارين'),
            ..._workout.exercises.map(
              (Exercise e) => Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg,
                  0,
                  AppSpace.lg,
                  AppSpace.sm,
                ),
                child: Row(
                  children: <Widget>[
                    GymIcon(
                      e.isDone ? GymIcons.check : GymIcons.radio,
                      size: 16,
                      color: e.isDone ? t.action : t.textFaint,
                      strokeWidth: e.isDone ? 2.4 : 1.7,
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: Text(
                        e.name,
                        style: AppText.body(t, size: 14).copyWith(
                          color: e.isDone ? t.textMuted : t.text,
                        ),
                      ),
                    ),
                    Text(
                      '${e.doneSets} من ${e.sets}',
                      style: AppText.caption(t, size: 13),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpace.xxl),
          ],
        ),
      ),
    );
  }
}
