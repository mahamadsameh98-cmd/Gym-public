import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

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
import '../../data/training/lift_log_store.dart';
import '../../data/training/lift_photo_store.dart';
import '../../data/training/weight_unit.dart';
import '../../models/lift_log.dart';
import '../../widgets/entitlement_gate.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../inbody/inbody_camera_screen.dart';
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
    this.store,
  });

  final ApiClient api;
  final Workout workout;

  /// Where a set's numbers are kept. The device, unless a test hands in
  /// another store.
  final LiftLogStore? store;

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

  /// Every set is a row of its own, written the moment it is logged.
  late final LiftLogStore _log = widget.store ?? PrefsLiftLogStore();
  WeightUnit _unit = WeightUnit.kg;
  final TextEditingController _weight = TextEditingController();
  final TextEditingController _reps = TextEditingController();

  /// Set when the row could not be written, so the screen never pretends a
  /// set is on the device when it is not.
  String? _setFailed;

  /// The row the last logged set wrote, and the picture of its machine when
  /// he takes one. The photo is an extra on a record that already stands: a
  /// member who never takes one has a complete log.
  String? _lastSetId;
  String? _lastPhoto;
  String? _photoFailed;
  late final LiftPhotoStore _photos = LiftPhotoStore();

  /// The library record for each exercise in this session, so the movement has
  /// a picture and not only a name. Loaded once; a missing record is a missing
  /// picture, not an error on the screen.
  Map<String, CatalogExercise> _library = const <String, CatalogExercise>{};

  @override
  void initState() {
    super.initState();
    unawaited(_loadLibrary());
    unawaited(_loadUnit());
    _seedReps();
  }

  Future<void> _loadUnit() async {
    try {
      final WeightUnit unit = await WeightUnitStore().read();
      if (mounted) {
        setState(() => _unit = unit);
      }
    } on Object {
      // Kilograms are the default, and the stored number is kilograms either
      // way: the unit only decides how it is typed.
    }
  }

  /// The repetitions field starts at what the session prescribes, and follows
  /// the movement the member is on.
  void _seedReps() {
    final Exercise? current = _current;
    _reps.text = current != null && current.reps > 0 ? '${current.reps}' : '';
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
    _weight.dispose();
    _reps.dispose();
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
    setState(() {
      _busy = true;
      _setFailed = null;
    });

    // The set reaches the device before anything else can fail. A member
    // logging in a gym basement with no signal keeps the set; the session
    // counter below is what a server would have answered.
    final String? setId = await _writeSet(exercise);
    if (mounted && setId != null) {
      setState(() {
        _lastSetId = setId;
        _lastPhoto = null;
        _photoFailed = null;
      });
    }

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
    _seedReps();
    _startRest();
    if (_current == null) {
      await _saveCompletion();
    }
  }

  /// One set, as a row of its own, on this device.
  ///
  /// It carries the movement's own convention ([LiftLoad]) because a number
  /// without it is not a record: 20 kg is a dumbbell in each hand for one
  /// exercise and the plates on the bar for another, and the two are never
  /// compared as one record. A movement with no library record has no id to
  /// file the row under, and a timed set has no repetitions to count: those
  /// sets still count in the session, they just have no number to keep.
  Future<String?> _writeSet(Exercise exercise) async {
    final CatalogExercise? library = _currentLibrary;
    final int? reps = parseCount(_reps.text) ??
        (exercise.reps > 0 ? exercise.reps : null);
    if (library == null || reps == null) {
      return null;
    }
    try {
      final Member member = await widget.api.currentMember();
      final double? typed = parseWeight(_weight.text);
      final LiftEntry row = await _log.log(
        member.id,
        exerciseId: library.id,
        exerciseName: library.name,
        load: library.load,
        weightKg: typed == null ? null : toKilograms(typed, _unit),
        sets: 1,
        reps: reps,
        at: DateTime.now(),
      );
      return row.id;
    } on Object {
      if (mounted) {
        setState(() => _setFailed = 'المجموعة ما اتحفظتش على الجهاز. جرّب تاني.');
      }
      return null;
    }
  }

  /// The machine he just used, photographed and filed with the set.
  ///
  /// The picture is taken by the same camera the report reader uses, then
  /// copied into the app's own directory under the row's id, so it survives
  /// the camera's cache being cleared. A photo that fails costs the photo: the
  /// set is already written and stays written.
  Future<void> _attachPhoto() async {
    final String? id = _lastSetId;
    if (id == null) {
      return;
    }
    final String? shot = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (_) => const InBodyCameraScreen()),
    );
    if (shot == null || !mounted) {
      return;
    }
    try {
      final Uint8List bytes = await File(shot).readAsBytes();
      final String saved = await _photos.save(id, bytes);
      final Member member = await widget.api.currentMember();
      final LiftEntry? row = await _log.attachPhoto(member.id, id, saved);
      if (!mounted) {
        return;
      }
      setState(() {
        if (row == null) {
          _photoFailed = 'المجموعة مش موجودة، فالصورة ما اتربطتش.';
        } else {
          _lastPhoto = saved;
          _photoFailed = null;
        }
      });
    } on Object {
      if (mounted) {
        setState(() => _photoFailed = 'الصورة ما اتحفظتش. جرّب تاني.');
      }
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
                      // A timed set has no repetitions to count and no number
                      // to keep: it says its seconds, and the fields would be
                      // asking for something that does not exist.
                      if (current.reps > 0) ...<Widget>[
                      const SizedBox(height: AppSpace.md),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            child: TextField(
                              key: const Key('session-weight'),
                              controller: _weight,
                              keyboardType: const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              textDirection: TextDirection.ltr,
                              decoration: InputDecoration(
                                labelText: 'الوزن (${_unit.short})',
                                hintText: 'لو فاضي يبقى وزن الجسم',
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpace.md),
                          Expanded(
                            child: TextField(
                              key: const Key('session-reps'),
                              controller: _reps,
                              keyboardType: TextInputType.number,
                              textDirection: TextDirection.ltr,
                              decoration: const InputDecoration(
                                labelText: 'التكرارات',
                              ),
                            ),
                          ),
                        ],
                      ),
                      // How the number is read, on the screen where he types
                      // it: the same number means different things on a
                      // dumbbell, a bar and a machine.
                      if (_currentLibrary != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            _currentLibrary!.load.hint,
                            style: AppText.caption(t, size: 12),
                          ),
                        ),
                      ],
                      if (_setFailed != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            _setFailed!,
                            style: AppText.caption(t, size: 12)
                                .copyWith(color: t.danger),
                          ),
                        ),
                      const SizedBox(height: AppSpace.lg),
                      AppButton(
                        label: _busy ? 'بيتسجل...' : 'خلصت المجموعة',
                        busy: _busy,
                        onPressed: _busy ? null : _logSet,
                      ),
                      // The set is already on the device: the picture is an
                      // extra he can take now, or never.
                      if (_lastSetId != null) ...<Widget>[
                        const SizedBox(height: AppSpace.sm),
                        AppButton(
                          key: const Key('session-photo'),
                          label: _lastPhoto == null
                              ? 'صوّر الجهاز'
                              : 'غيّر صورة الجهاز',
                          tone: AppButtonTone.outline,
                          expand: false,
                          onPressed: _attachPhoto,
                        ),
                        if (_lastPhoto != null)
                          Padding(
                            padding: const EdgeInsets.only(top: AppSpace.sm),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(AppRadius.button),
                              child: Image.file(
                                File(_lastPhoto!),
                                key: const Key('session-photo-image'),
                                height: 120,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        if (_photoFailed != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              _photoFailed!,
                              style: AppText.caption(t, size: 12)
                                  .copyWith(color: t.danger),
                            ),
                          ),
                      ],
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
