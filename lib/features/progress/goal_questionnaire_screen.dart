import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/goals/goal_engine.dart';
import '../../data/goals/goal_store.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

/// The way into a goal for someone who has never had a scan.
///
/// The camera used to be the only door, which locked out most members. This is
/// the default path: his own answers, with the camera offered inside as a
/// shortcut for anyone who has a sheet, never as a gate. Every question he
/// skips is named with what the app will estimate instead, and every number the
/// engine computes says where it came from.
class GoalQuestionnaireScreen extends StatefulWidget {
  const GoalQuestionnaireScreen({
    super.key,
    required this.store,
    this.onOpenCamera,
    this.startingWeightKg,
    this.startingBodyFatPercent,
    this.scanDate,
  });

  final GoalStore store;

  /// The InBody door, offered beside the questions.
  final VoidCallback? onOpenCamera;

  /// What a scan already knows, so he does not type it again.
  final double? startingWeightKg;
  final double? startingBodyFatPercent;
  final DateTime? scanDate;

  @override
  State<GoalQuestionnaireScreen> createState() =>
      _GoalQuestionnaireScreenState();
}

class _GoalQuestionnaireScreenState extends State<GoalQuestionnaireScreen> {
  final TextEditingController _weight = TextEditingController();
  final TextEditingController _target = TextEditingController();

  /// The form is open until he saves, and again only when he asks to edit.
  bool _editing = true;
  final TextEditingController _height = TextEditingController();
  final TextEditingController _age = TextEditingController();

  GoalSex? _sex;
  GoalActivity _activity = GoalActivity.light;
  GoalKind _goal = GoalKind.lose;
  GoalPace _pace = GoalPace.steady;

  StoredGoal? _result;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.startingWeightKg != null) {
      _weight.text = widget.startingWeightKg!.toStringAsFixed(1);
    }
    _load();
  }

  Future<void> _load() async {
    final StoredGoal? saved = await widget.store.read();
    if (mounted) {
      // Saved: the form gives way to the panel.
      setState(() {
        _result = saved;
        _editing = false;
      });
    }
  }

  @override
  void dispose() {
    _weight.dispose();
    _target.dispose();
    _height.dispose();
    _age.dispose();
    super.dispose();
  }

  double? _number(TextEditingController c) {
    final double? v = double.tryParse(c.text.trim());
    return v == null || v <= 0 ? null : v;
  }

  Future<void> _compute(AppTokens t) async {
    final double? weight = _number(_weight);
    final double? height = _number(_height);
    final int? age = int.tryParse(_age.text.trim());
    if (_sex == null) {
      setState(() => _error = 'محتاجين نعرف الجنس عشان نحسب السعرات، ومش بنستخدمه في حاجة تانية.');
      return;
    }
    if (weight == null || height == null || age == null || age < 12 || age > 100) {
      setState(() => _error = 'الوزن والطول والسن لازم يكونوا أرقام حقيقية عشان الحساب يطلع صح.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final GoalInputs inputs = GoalInputs(
      weightKg: weight,
      heightCm: height,
      age: age,
      sex: _sex!,
      activity: _activity,
      goal: _goal,
      pace: _pace,
      bodyFatPercent: widget.startingBodyFatPercent,
      targetKg: _number(_target),
    );
    final GoalResult result = computeGoal(inputs);
    final String source = widget.startingBodyFatPercent != null &&
            widget.scanDate != null
        ? 'من قراية ${_day(widget.scanDate!)}، والباقي من إجاباتك'
        : 'محسوبة من وزنك وطولك وسنك ونشاطك';
    final StoredGoal stored = StoredGoal(
      inputs: inputs,
      result: result,
      source: source,
      version: GoalResult.version,
      computedAt: DateTime.now(),
    );
    await widget.store.write(stored);
    if (!mounted) {
      return;
    }
    setState(() {
      _result = stored;
      _busy = false;
    });
  }

  String _day(DateTime d) => '${d.day} ${_months[d.month - 1]}';

  static const List<String> _months = <String>[
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final StoredGoal? result = _result;
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            ScreenHeader(
              title: 'هدفك',
              subtitle: 'جاوب اللي تحبه، واحنا نحسب الباقي',
              trailing: widget.onOpenCamera == null
                  ? null
                  : TextButton(
                      key: const Key('goal-open-camera'),
                      onPressed: widget.onOpenCamera,
                      child: Text('عندي تقرير InBody',
                          style: AppText.label(t, size: 12)),
                    ),
            ),
            if (result != null && !_editing) ...<Widget>[
              _resultCard(t, result),
              const SizedBox(height: AppSpace.md),
              _panel(t, result),
              const SizedBox(height: AppSpace.lg),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg, 0, AppSpace.lg, AppSpace.xxl),
                child: AppButton(
                  key: const Key('goal-edit'),
                  label: 'تعديل',
                  tone: AppButtonTone.outline,
                  onPressed: () => setState(() => _editing = true),
                ),
              ),
            ],
            if (result == null || _editing) ...<Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: _question(
                    t,
                    key: const Key('goal-weight'),
                    title: 'وزنك الحالي',
                    hint: 'كيلوجرام',
                    controller: _weight,
                  ),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: _question(
                    t,
                    key: const Key('goal-target'),
                    title: 'الوزن المستهدف',
                    hint: 'كيلوجرام',
                    controller: _target,
                  ),
                ),
              ],
            ),
            _question(
              t,
              key: const Key('goal-height'),
              title: 'طولك',
              hint: 'سنتيمتر',
              controller: _height,
            ),
            _question(
              t,
              key: const Key('goal-age'),
              title: 'العمر',
              hint: 'سنة',
              controller: _age,
            ),
            _dropdown<GoalSex>(
              t,
              key: const Key('goal-sex'),
              title: 'الجنس',
              values: GoalSex.values,
              selected: _sex,
              label: (GoalSex s) => s.label,
              onPick: (GoalSex s) => setState(() => _sex = s),
            ),
            _choice<GoalActivity>(
              t,
              title: 'مستوى النشاط اليومي',
              values: GoalActivity.values,
              selected: _activity,
              label: (GoalActivity a) => a.label,
              onPick: (GoalActivity a) => setState(() => _activity = a),
            ),
            _dropdown<GoalKind>(
              t,
              key: const Key('goal-kind'),
              title: 'هدفك',
              values: GoalKind.values,
              selected: _goal,
              label: (GoalKind g) => g.label,
              onPick: (GoalKind g) => setState(() => _goal = g),
            ),
            if (_goal == GoalKind.lose)
              _choice<GoalPace>(
                t,
                title: 'تنزل بسرعة قد إيه؟',
                values: GoalPace.values,
                selected: _pace,
                label: (GoalPace p) => '${p.label} · ${p.kgPerWeek} كجم في الأسبوع',
                onPick: (GoalPace p) => setState(() => _pace = p),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg, 0, AppSpace.lg, AppSpace.md),
                child: Text(
                  _error!,
                  key: const Key('goal-error'),
                  style: AppText.caption(t, size: 13).copyWith(color: t.danger),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.xxl),
              child: AppButton(
                key: const Key('goal-compute'),
                label: _busy ? 'بيتحسب...' : 'احسب هدفك',
                onPressed: _busy ? null : () => _compute(t),
              ),
            ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _resultCard(AppTokens t, StoredGoal goal) {
    final GoalResult r = goal.result;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, 0),
      child: SurfaceCard(
        key: const Key('goal-result'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('هدفك اليومي', style: AppText.title(t, size: 16)),
            const SizedBox(height: AppSpace.sm),
            Text('${r.target} سعرة حرارية',
                style: AppText.h2(t, size: 26).copyWith(color: t.action)),
            const SizedBox(height: 4),
            // Where the number came from, in his words.
            Text(goal.source,
                key: const Key('goal-source'),
                style: AppText.caption(t, size: 13)),
            const SizedBox(height: AppSpace.sm),
            Text(
              'بروتين ${r.proteinG} جرام · دهون ${r.fatG} جرام · كارب ${r.carbG} جرام',
              style: AppText.body(t, size: 13),
            ),
            const SizedBox(height: 6),
            // The gap between burn and target, at the rate he chose.
            Text(
              'حرقك اليومي ${r.maintenance} سعرة · عجز ${r.maintenance - r.target} سعرة في اليوم ≈ ${(goal.inputs.pace.kgPerWeek).toStringAsFixed(2)} كجم في الأسبوع',
              key: const Key('goal-deficit'),
              style: AppText.caption(t, size: 13),
            ),
            const SizedBox(height: 4),
            Text(
              'الحساب على ${r.formula}',
              style: AppText.caption(t, size: 13),
            ),
            if (r.capped) ...<Widget>[
              const SizedBox(height: 6),
              // A capped target says it was capped instead of showing a number
              // it did not honour.
              Text(
                'الرقم ده متحدد بحد أدنى أو أقصى آمن، مش بالحساب الخام.',
                key: const Key('goal-capped'),
                style: AppText.caption(t, size: 13).copyWith(color: t.accent),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _question(
    AppTokens t, {
    required Key key,
    required String title,
    required String hint,
    required TextEditingController controller,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.md),
      child: SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: AppText.label(t, size: 14)),
            const SizedBox(height: 6),
            TextField(
              key: key,
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              style: AppText.body(t),
              decoration: InputDecoration(hintText: hint),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sexRow(AppTokens t) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.md),
      child: SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('الجنس', style: AppText.label(t, size: 14)),
            const SizedBox(height: 4),
            // Said plainly, because it is the one question with no skip.
            Text(
              'بيتستخدم في حساب السعرات وبس.',
              style: AppText.caption(t, size: 13),
            ),
            const SizedBox(height: AppSpace.sm),
            Row(
              children: <Widget>[
                for (final GoalSex s in GoalSex.values) ...<Widget>[
                  Expanded(
                    child: InkWell(
                      key: Key('goal-sex-${s.name}'),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      onTap: () => setState(() => _sex = s),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: _sex == s ? t.actionSoft : t.card,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          border: Border.all(
                              color: _sex == s ? t.action : t.border),
                        ),
                        child: Text(
                          s.label,
                          textAlign: TextAlign.center,
                          style: AppText.label(t, size: 13),
                        ),
                      ),
                    ),
                  ),
                  if (s != GoalSex.values.last) const SizedBox(width: AppSpace.sm),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// One answer chosen from a list: a field with an arrow, not a row of pills.
  Widget _dropdown<T>(
    AppTokens t, {
    required Key key,
    required String title,
    required List<T> values,
    required T? selected,
    required String Function(T) label,
    required void Function(T) onPick,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.md),
      child: SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: AppText.label(t, size: 14)),
            const SizedBox(height: 6),
            DropdownButtonHideUnderline(
              child: DropdownButton<T>(
                key: key,
                isExpanded: true,
                value: selected,
                hint: Text('اختار', style: AppText.body(t, size: 14)),
                dropdownColor: t.card,
                icon: Icon(Icons.keyboard_arrow_down, color: t.textMuted),
                style: AppText.body(t, size: 14),
                items: <DropdownMenuItem<T>>[
                  for (final T v in values)
                    DropdownMenuItem<T>(value: v, child: Text(label(v))),
                ],
                onChanged: (T? v) {
                  if (v != null) {
                    onPick(v);
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// What he answered, once it is saved: the numbers he gave, the target he is
  /// aiming at, and where he is against it.
  Widget _panel(AppTokens t, StoredGoal goal) {
    final GoalInputs i = goal.inputs;
    final double? target = i.targetKg;
    final String direction = target == null
        ? ''
        : (target < i.weightKg
            ? 'فاضل ${(i.weightKg - target).toStringAsFixed(1)} كجم تنزلهم'
            : (target > i.weightKg
                ? 'فاضل ${(target - i.weightKg).toStringAsFixed(1)} كجم تطلعهم'
                : 'انت على الوزن المستهدف'));
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, 0),
      child: SurfaceCard(
        key: const Key('goal-panel'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('بياناتك', style: AppText.title(t, size: 16)),
            const SizedBox(height: AppSpace.sm),
            _row(t, 'الوزن الحالي', '${i.weightKg.toStringAsFixed(1)} كجم'),
            _row(t, 'الوزن المستهدف',
                target == null ? 'مش محدد' : '${target.toStringAsFixed(1)} كجم'),
            if (direction.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(direction,
                  key: const Key('goal-panel-progress'),
                  style: AppText.caption(t, size: 13)
                      .copyWith(color: t.action)),
            ],
            const SizedBox(height: AppSpace.sm),
            _row(t, 'الطول', '${i.heightCm.toStringAsFixed(0)} سم'),
            _row(t, 'العمر', '${i.age}'),
            _row(t, 'الجنس', i.sex.label),
            _row(t, 'مستوى النشاط', i.activity.label),
            _row(t, 'هدفك', i.goal.label),
          ],
        ),
      ),
    );
  }

  Widget _row(AppTokens t, String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: <Widget>[
            Text(label, style: AppText.caption(t, size: 13)),
            const Spacer(),
            Text(value, style: AppText.label(t, size: 13.5)),
          ],
        ),
      );

  Widget _choice<T>(
    AppTokens t, {
    required String title,
    required List<T> values,
    required T selected,
    required String Function(T) label,
    required void Function(T) onPick,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.md),
      child: SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: AppText.label(t, size: 14)),
            const SizedBox(height: AppSpace.sm),
            Wrap(
              spacing: AppSpace.sm,
              runSpacing: AppSpace.sm,
              children: <Widget>[
                for (final T v in values)
                  InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    onTap: () => onPick(v),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: v == selected ? t.actionSoft : t.card,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(
                            color: v == selected ? t.action : t.border),
                      ),
                      child: Text(label(v), style: AppText.label(t, size: 12.5)),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
