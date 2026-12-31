import 'dart:io';

import 'package:flutter/material.dart';

import '../../data/training/lift_log_store.dart';
import '../../data/training/weight_unit.dart';
import '../../models/exercise_catalog.dart';
import '../../models/lift_log.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import 'exercise_thumb.dart';

/// One exercise: what he lifted on it, newest first, and the number that
/// matters at the top.
///
/// Every row is a record he made. A new weight adds a row; correcting one
/// changes that row in place and marks it, with the number it replaced still
/// legible, so the history never quietly rewrites itself. The top of the screen
/// reads only records with this exercise's own load convention, which is why a
/// per-hand dumbbell number is never compared with a bar's plates.
class ExerciseLogScreen extends StatefulWidget {
  const ExerciseLogScreen({
    super.key,
    required this.memberId,
    required this.exercise,
    required this.store,
    this.unit = WeightUnit.kg,
    this.photoPath,
  });

  final String memberId;
  final CatalogExercise exercise;
  final LiftLogStore store;

  /// The member's own photo of the machine, when this exercise is one of his
  /// own machines rather than a library exercise. The card shows it instead of
  /// the library drawing.
  final String? photoPath;

  /// The unit every number on this screen is written in. Records are stored in
  /// kilograms either way.
  final WeightUnit unit;

  @override
  State<ExerciseLogScreen> createState() => _ExerciseLogScreenState();
}

/// How much of the history the chart draws. The window is counted back from
/// his newest record, not from today: a member who last trained in March still
/// sees March instead of an empty chart in December.
enum _ChartRange {
  month('آخر شهر', 30),
  quarter('آخر 3 شهور', 90),
  all('الكل', 0);

  const _ChartRange(this.label, this.days);

  final String label;
  final int days;
}

class _ExerciseLogScreenState extends State<ExerciseLogScreen> {
  List<LiftEntry> _entries = const <LiftEntry>[];
  _ChartRange _range = _ChartRange.quarter;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final List<LiftEntry> rows = await widget.store
        .entries(widget.memberId, exerciseId: widget.exercise.id);
    if (!mounted) {
      return;
    }
    setState(() {
      _entries = rows;
      _loading = false;
    });
  }

  Future<void> _logNew() async {
    final _LiftInput? input = await _showSheet(
      title: 'وزن جديد على ${widget.exercise.name}',
      note: 'ده رقم جديد، بيتحفظ في يومه ويفضل في السجل.',
      confirm: 'سجّل',
      initial: _entries.isEmpty ? null : _entries.first,
      fieldKey: 'log-new',
    );
    if (input == null) {
      return;
    }
    await widget.store.log(
      widget.memberId,
      exerciseId: widget.exercise.id,
      exerciseName: widget.exercise.name,
      load: widget.exercise.load,
      weightKg: input.weightKg,
      sets: input.sets,
      reps: input.reps,
      at: input.at,
      note: input.note,
    );
    await _load();
  }

  Future<void> _correct(LiftEntry entry) async {
    final _LiftInput? input = await _showSheet(
      title: 'تصحيح تسجيل قديم',
      note: 'الرقم الغلط بيتغيّر مكانه، والقديم يفضل مكتوب إنه اتعدّل.',
      confirm: 'عدّل',
      initial: entry,
      fieldKey: 'log-correct',
    );
    if (input == null) {
      return;
    }
    await widget.store.correct(
      widget.memberId,
      entryId: entry.id,
      weightKg: input.weightKg,
      sets: input.sets,
      reps: input.reps,
      at: input.at,
      note: input.note,
    );
    await _load();
  }

  Future<_LiftInput?> _showSheet({
    required String title,
    required String note,
    required String confirm,
    required LiftEntry? initial,
    required String fieldKey,
  }) {
    return showModalBottomSheet<_LiftInput>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) => _LiftSheet(
        title: title,
        note: note,
        confirm: confirm,
        load: widget.exercise.load,
        unit: widget.unit,
        initial: initial,
        fieldKey: fieldKey,
      ),
    );
  }

  /// What sits under the name: the library's English name when there is one,
  /// the category when there is not, and nothing at all for a machine he named
  /// himself — the name is already the whole story.
  String? _subtitle() {
    if (widget.exercise.hasArabicName) {
      final String english = widget.exercise.nameEn.trim();
      return english.isEmpty ? null : english;
    }
    final String category = widget.exercise.category.trim();
    return category.isEmpty ? null : category;
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final List<LiftEntry> withWeight = <LiftEntry>[
      for (final LiftEntry e in _entries)
        if (e.weightKg != null) e,
    ];
    final LiftEntry? latest = _entries.isEmpty ? null : _entries.first;
    final LiftEntry? best = withWeight.isEmpty
        ? null
        : withWeight.reduce((LiftEntry a, LiftEntry b) =>
            (b.weightKg ?? 0) > (a.weightKg ?? 0) ? b : a);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            ScreenHeader(
              title: widget.exercise.name,
              subtitle: _subtitle(),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      key: const Key('exercise-log-list'),
                      padding: const EdgeInsets.fromLTRB(
                          AppSpace.lg, 0, AppSpace.lg, AppSpace.xl),
                      children: <Widget>[
                        _headline(t, latest, best),
                        const SizedBox(height: AppSpace.md),
                        if (withWeight.length >= 2)
                          _chartCard(t, withWeight),
                        if (withWeight.length >= 2)
                          const SizedBox(height: AppSpace.md),
                        if (_entries.isEmpty)
                          _empty(t)
                        else
                          for (final LiftEntry entry in _entries)
                            Padding(
                              padding:
                                  const EdgeInsets.only(bottom: AppSpace.sm),
                              child: _row(t, entry),
                            ),
                      ],
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.lg),
              child: AppButton(
                key: const Key('exercise-log-new'),
                label: widget.exercise.load == LiftLoad.bodyweight
                    ? 'سجّل عدّات'
                    : 'سجّل وزن جديد',
                onPressed: _logNew,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// His own photo of his own machine, else the library drawing.
  Widget _headThumb(String? libraryImage) {
    final String? path = widget.photoPath;
    if (path != null && path.isNotEmpty) {
      final File file = File(path);
      if (file.existsSync()) {
        return ClipRRect(
          borderRadius: AppRadius.smAll,
          child: Image.file(
            file,
            key: const Key('log-machine-photo'),
            width: 56,
            height: 56,
            fit: BoxFit.cover,
          ),
        );
      }
    }
    return ExerciseThumb(
      path: libraryImage,
      size: 56,
      keyPrefix: 'log-image-${widget.exercise.id}',
    );
  }

  Widget _headline(AppTokens t, LiftEntry? latest, LiftEntry? best) {
    final String? image = widget.exercise.image;
    return SurfaceCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _headThumb(image),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('آخر تسجيل', style: AppText.caption(t, size: 12)),
                const SizedBox(height: 2),
                Text(
                  latest == null
                      ? '—'
                      : _figure(latest),
                  key: const Key('log-latest'),
                  style: AppText.h1(t, size: 24),
                ),
                const SizedBox(height: 4),
                Text(
                  latest == null
                      ? 'لسه مفيش تسجيل على التمرين ده'
                      : '${shortDate(latest.at)} · ${latest.sets} × ${ltr('${latest.reps}')}',
                  style: AppText.caption(t, size: 12),
                ),
                if (best != null && best.weightKg != null) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    'أعلى وزن ${formatWeight(best.weightKg!, widget.unit)} · ${best.loadLabel}',
                    key: const Key('log-best'),
                    style: AppText.caption(t, size: 12)
                        .copyWith(color: t.action),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _figure(LiftEntry entry) {
    if (entry.weightKg == null) {
      return '${ltr('${entry.reps}')} عدّة';
    }
    return formatWeight(entry.weightKg!, widget.unit);
  }

  Widget _chartCard(AppTokens t, List<LiftEntry> withWeight) {
    // Oldest first, so the line reads left to right in time.
    final List<LiftEntry> history = withWeight.reversed.toList(growable: false);

    // One line, one meaning: the convention his newest record uses. An older
    // record measured a different way — a machine stack after a bar, a
    // per-hand dumbbell after a stack — is not a point on this line, and the
    // card says how many were left out instead of drawing a jump that never
    // happened.
    final LiftLoad convention = history.last.load;
    final List<LiftEntry> comparable = <LiftEntry>[
      for (final LiftEntry e in history)
        if (e.load == convention) e,
    ];
    final int skipped = history.length - comparable.length;

    final LiftEntry newest = comparable.last;
    final List<LiftEntry> points = _range == _ChartRange.all
        ? comparable
        : <LiftEntry>[
            for (final LiftEntry e in comparable)
              if (!e.at.isBefore(
                  newest.at.subtract(Duration(days: _range.days))))
                e,
          ];
    final bool enough = points.length >= 2;
    return SurfaceCard(
      key: const Key('log-chart'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'الوزن مع الوقت · ${convention.short}',
                  key: const Key('log-chart-title'),
                  style: AppText.label(t, size: 14),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                for (final _ChartRange range in _ChartRange.values)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: AppSpace.sm),
                    child: _RangeChip(
                      key: Key('log-chart-range-${range.name}'),
                      label: range.label,
                      on: _range == range,
                      onTap: () => setState(() => _range = range),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          if (enough)
            SizedBox(
              height: 96,
              child: CustomPaint(
                painter: _LiftLinePainter(
                  values: <double>[
                    for (final LiftEntry e in points) e.weightKg ?? 0,
                  ],
                  line: t.action,
                  dot: t.action,
                  grid: t.border,
                ),
                child: const SizedBox.expand(),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
              child: Text(
                'مفيش تسجيلات كفاية في المدى ده عشان نرسم خط.',
                key: const Key('log-chart-thin'),
                style: AppText.meta(t, size: 13),
              ),
            ),
          if (enough) ...<Widget>[
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                Text(
                  '${shortDate(points.first.at)} · ${formatWeight(points.first.weightKg!, widget.unit)}',
                  style: AppText.caption(t, size: 11),
                ),
                const Spacer(),
                Text(
                  '${shortDate(points.last.at)} · ${formatWeight(points.last.weightKg!, widget.unit)}',
                  style: AppText.caption(t, size: 11),
                ),
              ],
            ),
          ],
          if (skipped > 0) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              '$skipped تسجيل بمعيار تحميل تاني، مش على الرسم',
              key: const Key('log-chart-skipped'),
              style: AppText.caption(t, size: 11),
            ),
          ],
        ],
      ),
    );
  }

  Widget _empty(AppTokens t) => SurfaceCard(
        key: const Key('exercise-log-empty'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('أول تسجيل', style: AppText.title(t, size: 16)),
            const SizedBox(height: 4),
            Text(
              widget.exercise.load == LiftLoad.bodyweight
                  ? 'سجّل العدّات اللي عملتها. وزن الجسم مش مطلوب، ولو حطيت وزن خارجي اكتبه في خانة الوزن المضاف.'
                  : 'سجّل الوزن والمجموعات والتكرارات. ${widget.exercise.load.hint}.',
              style: AppText.body(t, size: 14),
            ),
          ],
        ),
      );

  Widget _row(AppTokens t, LiftEntry entry) {
    return SurfaceCard(
      key: Key('log-entry-${entry.id}'),
      padding: const EdgeInsets.all(AppSpace.md),
      onTap: () => _correct(entry),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(_figure(entry), style: AppText.label(t, size: 16)),
                    if (entry.weightKg != null) ...<Widget>[
                      const SizedBox(width: 6),
                      Text(entry.loadLabel,
                          style: AppText.caption(t, size: 11)
                              .copyWith(color: t.textMuted)),
                    ],
                    const SizedBox(width: AppSpace.sm),
                    if (entry.wasCorrected)
                      Container(
                        key: Key('log-entry-corrected-${entry.id}'),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: t.surfaceAlt,
                          borderRadius:
                              BorderRadius.circular(AppRadius.button),
                          border: Border.all(color: t.border),
                        ),
                        child: Text(
                          entry.replacedWeightKg == null
                              ? 'معدّل'
                              : 'معدّل · كان ${formatWeight(entry.replacedWeightKg!, widget.unit)}',
                          style: AppText.caption(t, size: 11)
                              .copyWith(color: t.textMuted),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${entry.sets} مجموعات × ${ltr('${entry.reps}')} · ${weekdayName(entry.at)} ${shortDate(entry.at)}',
                  style: AppText.caption(t, size: 12),
                ),
                if (entry.note != null && entry.note!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(entry.note!,
                      style: AppText.caption(t, size: 12)
                          .copyWith(color: t.textMuted)),
                ],
              ],
            ),
          ),
          // The picture he took of the machine, beside the number it belongs
          // to. A file that is no longer there costs the picture, not the row.
          if (entry.photoPath != null)
            Padding(
              padding: const EdgeInsets.only(right: AppSpace.sm),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.button),
                child: Image.file(
                  File(entry.photoPath!),
                  key: Key('log-entry-photo-${entry.id}'),
                  width: 44,
                  height: 44,
                  fit: BoxFit.cover,
                  errorBuilder: (BuildContext _, Object __, StackTrace? ___) =>
                      const SizedBox.shrink(),
                ),
              ),
            ),
          Text('تصحيح',
              style: AppText.caption(t, size: 12).copyWith(color: t.action)),
        ],
      ),
    );
  }
}

/// The one form a weight is typed in, for both a new record and a correction.
///
/// The sheet says which of the two it is, and what the number means for this
/// exercise: a dumbbell's weight is per hand, a bar's is the plates on it, a
/// machine's is the load shown, and a bodyweight exercise asks for repetitions
/// first with the added weight as an extra.
class _LiftSheet extends StatefulWidget {
  const _LiftSheet({
    required this.title,
    required this.note,
    required this.confirm,
    required this.load,
    required this.unit,
    required this.fieldKey,
    this.initial,
  });

  final String title;
  final String note;
  final String confirm;
  final LiftLoad load;
  final WeightUnit unit;
  final LiftEntry? initial;
  final String fieldKey;

  @override
  State<_LiftSheet> createState() => _LiftSheetState();
}

class _LiftSheetState extends State<_LiftSheet> {
  late final TextEditingController _weight = TextEditingController(
      text: widget.initial?.weightKg == null
          ? ''
          : plainFigure(
              displayWeight(widget.initial!.weightKg!, widget.unit)));
  late final TextEditingController _sets = TextEditingController(
      text: widget.initial == null ? '' : '${widget.initial!.sets}');
  late final TextEditingController _reps = TextEditingController(
      text: widget.initial == null ? '' : '${widget.initial!.reps}');
  late final TextEditingController _note = TextEditingController(
      text: widget.initial?.note ?? '');
  late DateTime _at = widget.initial?.at ?? DateTime.now();
  String? _error;

  bool get _needsWeight => widget.load != LiftLoad.bodyweight;

  @override
  void dispose() {
    _weight.dispose();
    _sets.dispose();
    _reps.dispose();
    _note.dispose();
    super.dispose();
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  void _submit() {
    final String rawWeight = _weight.text.trim();
    final double? weight = parseWeight(rawWeight);
    final int? sets = parseCount(_sets.text);
    final int? reps = parseCount(_reps.text);
    if (_needsWeight && weight == null) {
      setState(() => _error = 'اكتب الوزن بالأرقام، زي 40 أو 37.5');
      return;
    }
    if (!_needsWeight && rawWeight.isNotEmpty && weight == null) {
      setState(() => _error = 'الوزن المضاف لازم يكون رقم أكبر من صفر');
      return;
    }
    if (sets == null || reps == null) {
      setState(() => _error = 'اكتب عدد المجموعات والتكرارات');
      return;
    }
    Navigator.of(context).pop(_LiftInput(
      weightKg: weight == null ? null : toKilograms(weight, widget.unit),
      sets: sets,
      reps: reps,
      at: _at,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final DateTime today = DateTime.now();
    final DateTime yesterday = today.subtract(const Duration(days: 1));
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpace.lg,
        right: AppSpace.lg,
        bottom: MediaQuery.of(context).viewInsets.bottom + AppSpace.lg,
      ),
      child: SurfaceCard(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(widget.title, style: AppText.title(t, size: 18)),
              const SizedBox(height: 4),
              Text(widget.note, style: AppText.caption(t, size: 13)),
              const SizedBox(height: AppSpace.md),
              TextField(
                key: Key('${widget.fieldKey}-weight'),
                controller: _weight,
                textDirection: TextDirection.ltr,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                style: AppText.h2(t, size: 20),
                decoration: InputDecoration(
                  labelText: widget.load.hint,
                  suffixText: widget.unit.label,
                  errorText: _error,
                ),
              ),
              const SizedBox(height: AppSpace.md),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      key: Key('${widget.fieldKey}-sets'),
                      controller: _sets,
                      textDirection: TextDirection.ltr,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: 'المجموعات'),
                    ),
                  ),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: TextField(
                      key: Key('${widget.fieldKey}-reps'),
                      controller: _reps,
                      textDirection: TextDirection.ltr,
                      keyboardType: TextInputType.number,
                      decoration:
                          const InputDecoration(labelText: 'التكرارات'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.md),
              TextField(
                key: Key('${widget.fieldKey}-note'),
                controller: _note,
                decoration: const InputDecoration(
                  labelText: 'ملاحظة (اختياري)',
                ),
              ),
              const SizedBox(height: AppSpace.md),
              Wrap(
                spacing: AppSpace.sm,
                runSpacing: AppSpace.sm,
                children: <Widget>[
                  _DayChip(
                    label: 'النهاردة',
                    selected: _sameDay(_at, today),
                    onTap: () => setState(() => _at = today),
                  ),
                  _DayChip(
                    label: 'امبارح',
                    selected: _sameDay(_at, yesterday),
                    onTap: () => setState(() => _at = yesterday),
                  ),
                  _DayChip(
                    label: _sameDay(_at, today) || _sameDay(_at, yesterday)
                        ? 'تاريخ تاني'
                        : '${_at.day}/${_at.month}',
                    selected:
                        !_sameDay(_at, today) && !_sameDay(_at, yesterday),
                    onTap: () async {
                      final DateTime? picked = await showDatePicker(
                        context: context,
                        initialDate: _at,
                        firstDate: DateTime(today.year - 5),
                        lastDate: today,
                      );
                      if (picked != null) {
                        setState(() => _at = picked);
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.lg),
              AppButton(
                key: Key('${widget.fieldKey}-confirm'),
                label: widget.confirm,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One window of the chart: emerald when it is the one being drawn.
class _RangeChip extends StatelessWidget {
  const _RangeChip({
    super.key,
    required this.label,
    required this.on,
    required this.onTap,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.pillAll,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: on ? t.action : t.surface,
          borderRadius: AppRadius.pillAll,
          border: Border.all(color: on ? t.action : t.border),
        ),
        child: Text(
          label,
          style: AppText.caption(t, size: 12)
              .copyWith(color: on ? t.onAction : t.textMuted),
        ),
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? t.actionSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.button),
          border: Border.all(color: selected ? t.action : t.border),
        ),
        child: Text(
          label,
          style: AppText.label(t, size: 13)
              .copyWith(color: selected ? t.action : t.textMuted),
        ),
      ),
    );
  }
}

class _LiftInput {
  const _LiftInput({
    required this.weightKg,
    required this.sets,
    required this.reps,
    required this.at,
    this.note,
  });

  final double? weightKg;
  final int sets;
  final int reps;
  final DateTime at;
  final String? note;
}

/// A plain line of the weights over time: one dot per record, no smoothing, no
/// invented points. The axis is the record order, because two records on the
/// same day are two visits and not one average.
class _LiftLinePainter extends CustomPainter {
  _LiftLinePainter({
    required this.values,
    required this.line,
    required this.dot,
    required this.grid,
  });

  final List<double> values;
  final Color line;
  final Color dot;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) {
      return;
    }
    double min = values.first;
    double max = values.first;
    for (final double v in values) {
      if (v < min) min = v;
      if (v > max) max = v;
    }
    final double span = (max - min) == 0 ? 1 : (max - min);
    final Paint gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, size.height - 1),
        Offset(size.width, size.height - 1), gridPaint);
    final Paint linePaint = Paint()
      ..color = line
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final Path path = Path();
    final double stepX = size.width / (values.length - 1);
    final List<Offset> points = <Offset>[];
    for (int i = 0; i < values.length; i++) {
      // The page reads right to left, so the first record sits at the right
      // edge and time runs towards the left. Drawing it the other way would
      // make the line disagree with the dates written under it.
      final double x = size.width - stepX * i;
      final double y = size.height -
          ((values[i] - min) / span) * (size.height - 12) -
          6;
      final Offset p = Offset(x, y);
      points.add(p);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(path, linePaint);
    final Paint dotPaint = Paint()..color = dot;
    for (final Offset p in points) {
      canvas.drawCircle(p, 3, dotPaint);
    }
  }

  @override
  bool shouldRepaint(_LiftLinePainter old) =>
      old.values != values || old.line != line;
}
