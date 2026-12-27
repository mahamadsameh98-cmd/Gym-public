import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/nutrition_plan.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../widgets/demo_note.dart';
import '../../widgets/awaiting_panel.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/day_strip.dart';
import '../../widgets/screen_header.dart';
import '../../util/format.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

/// The nutritionist's side of the weekly plan: pick the day, write the meals,
/// set the target, and save. The member reads the same plan and cannot edit it.
class PlanEditScreen extends StatefulWidget {
  const PlanEditScreen({
    super.key,
    required this.api,
    required this.memberId,
    required this.memberName,
  });

  final ApiClient api;

  /// Whose plan this is. The screen has no default member: a plan without a
  /// member is how the nutritionist ended up editing someone else's numbers.
  final String memberId;
  final String memberName;

  @override
  State<PlanEditScreen> createState() => _PlanEditScreenState();
}

class _PlanEditScreenState extends State<PlanEditScreen> {
  late Future<WeeklyPlan> _plan = widget.api.weeklyPlan(widget.memberId);
  late final TextEditingController _target = TextEditingController();

  /// The working copy: edits stay here until the nutritionist saves.
  List<PlanDay>? _days;
  int _day = 0;
  bool _saving = false;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    // The gap against the target has to move while she types it.
    _target.addListener(_onTargetChanged);
  }

  void _onTargetChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _target.removeListener(_onTargetChanged);
    _target.dispose();
    super.dispose();
  }

  void _adopt(WeeklyPlan plan) {
    _days ??= <PlanDay>[
      for (final PlanDay d in plan.days)
        PlanDay(label: d.label, meals: d.meals),
    ];
    if (_target.text.isEmpty) {
      // Writing the controller during build fires its listener, which calls
      // setState mid-build and throws. The plan is adopted after the frame
      // that showed it, once the tree is settled.
      final String text = '${plan.targetKcal}';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _target.text.isEmpty) {
          _target.text = text;
        }
      });
    }
  }

  Future<void> _save(WeeklyPlan plan) async {
    final List<PlanDay> days = _days!;
    final int target = int.tryParse(_target.text.trim()) ?? plan.targetKcal;
    setState(() => _saving = true);
    await widget.api.saveWeeklyPlan(
      WeeklyPlan(
        id: plan.id,
        memberId: widget.memberId,
        nutritionist: plan.nutritionist,
        updated: plan.updated,
        targetKcal: target,
        days: days,
      ),
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _saving = false;
      _dirty = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('الخطة اتحفظت، والعضو هيشوفها زي ما هي.')),
    );
  }

  Future<void> _editMeal(PlanDay day, int? index) async {
    final PlanMeal? before = index == null ? null : day.meals[index];
    final _MealDraft? draft = await showModalBottomSheet<_MealDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) =>
          _MealSheet(day: day.label, meal: before),
    );
    if (draft == null || !mounted) {
      return;
    }
    final List<PlanMeal> meals = List<PlanMeal>.of(day.meals);
    if (draft.remove) {
      if (index != null) {
        meals.removeAt(index);
      }
    } else if (index == null) {
      meals.add(draft.toMeal());
    } else {
      meals[index] = draft.toMeal();
    }
    setState(() {
      _days![_day] = PlanDay(label: day.label, meals: meals);
      _dirty = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<WeeklyPlan>(
          future: _plan,
          builder: (BuildContext context, AsyncSnapshot<WeeklyPlan> snap) {
            final WeeklyPlan? plan = snap.data;
            if (plan == null) {
              return AwaitingPanel(
                error: snap.hasError ? loadSentence(snap.error!) : null,
                onRetry: () => setState(() {
                  _plan = widget.api.weeklyPlan(widget.memberId);
                }),
              );
            }
            _adopt(plan);
            final List<PlanDay> days = _days!;
            final PlanDay day = days[_day];
            final int target =
                int.tryParse(_target.text.trim()) ?? plan.targetKcal;
            return ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                const DemoNote(),
                ScreenHeader(
                  title: 'خطة الأسبوع',
                  subtitle: widget.memberName == null
                      ? 'إنت اللي بتكتبها · العضو بيقراها بس'
                      : '${widget.memberName} · إنت اللي بتكتبها',
                ),
                DayStrip(
                  labels: <String>[for (final PlanDay d in days) d.label],
                  selected: _day,
                  onSelect: (int i) => setState(() => _day = i),
                ),
                SectionHeader(
                  title: 'يوم ${day.label}',
                  meta: '${_meals(day.meals.length)} · ${day.kcal} سعرة',
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg,
                    0,
                    AppSpace.lg,
                    AppSpace.sm,
                  ),
                  child: Text(
                    _gap(day.kcal, target),
                    style: AppText.meta(t, size: 13).copyWith(
                      color: day.kcal == target ? t.textMuted : t.accent,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg,
                    0,
                    AppSpace.lg,
                    AppSpace.md,
                  ),
                  child: AppTextField(
                    controller: _target,
                    label: 'هدف السعرات لليوم',
                    hint: '1900',
                    keyboardType: const TextInputType.numberWithOptions(),
                  ),
                ),
                if (day.meals.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      0,
                      AppSpace.lg,
                      AppSpace.md,
                    ),
                    child: Text(
                      'اليوم ده فاضي. ضيف أول وجبة عشان العضو يلاقي خطة يقراها.',
                      style: AppText.meta(t, size: 13),
                    ),
                  )
                else
                  for (int i = 0; i < day.meals.length; i++)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.lg,
                        0,
                        AppSpace.lg,
                        AppSpace.md,
                      ),
                      child: SurfaceCard(
                        onTap: () => _editMeal(day, i),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Text(
                                  day.meals[i].slot,
                                  style: AppText.label(t, size: 13),
                                ),
                                const SizedBox(width: AppSpace.sm),
                                Text(
                                  '${day.meals[i].kcal} سعرة',
                                  style: AppText.meta(t, size: 13),
                                ),
                                const Spacer(),
                                Tag(
                                  label: 'تعديل',
                                  tone: TagTone.neutral,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              day.meals[i].name,
                              style: AppText.body(t, size: 13),
                            ),
                            if (day.meals[i].note != null) ...<Widget>[
                              const SizedBox(height: 4),
                              Text(
                                day.meals[i].note!,
                                style: AppText.meta(t, size: 13),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg,
                    0,
                    AppSpace.lg,
                    AppSpace.sm,
                  ),
                  child: AppButton(
                    label: 'ضيف وجبة في ${day.label}',
                    tone: AppButtonTone.outline,
                    onPressed: () => _editMeal(day, null),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg,
                    AppSpace.sm,
                    AppSpace.lg,
                    AppSpace.md,
                  ),
                  child: AppButton(
                    label: 'حفظ الخطة',
                    busy: _saving,
                    onPressed: _saving ? null : () => _save(plan),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg,
                    0,
                    AppSpace.lg,
                    AppSpace.xxl,
                  ),
                  child: Text(
                    _dirty
                        ? 'فيه تعديلات لسه ما اتحفظتش.'
                        : 'آخر تحديث ${plan.updated} · العضو بيشوف الخطة للقراءة بس، وأي تعديل منه بيترفض.',
                    style: AppText.meta(t, size: 13),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The plan against its target, in words, while she writes it.
String _gap(int dayKcal, int target) {
  final int gap = target - dayKcal;
  if (gap == 0) {
    return 'خطة اليوم على الهدف بالظبط.';
  }
  if (gap > 0) {
    return 'خطة اليوم ناقصة $gap سعرة عن الهدف.';
  }
  return 'خطة اليوم زيادة ${-gap} سعرة عن الهدف.';
}

/// "وجبة" / "وجبتين" / "3 وجبات".
String _meals(int n) {
  if (n == 1) {
    return 'وجبة';
  }
  if (n == 2) {
    return 'وجبتين';
  }
  return '$n وجبات';
}

class _MealDraft {
  const _MealDraft({
    required this.slot,
    required this.name,
    required this.kcal,
    this.note,
    this.items = const <PlanItem>[],
    this.remove = false,
  });

  final String slot;
  final String name;
  final int kcal;
  final String? note;
  final List<PlanItem> items;
  final bool remove;

  PlanMeal toMeal() => PlanMeal(
        slot: slot,
        name: name,
        kcal: kcal,
        note: (note == null || note!.trim().isEmpty) ? null : note!.trim(),
        items: items,
      );
}

class _MealSheet extends StatefulWidget {
  const _MealSheet({required this.day, this.meal});

  final String day;
  final PlanMeal? meal;

  @override
  State<_MealSheet> createState() => _MealSheetState();
}

class _MealSheetState extends State<_MealSheet> {
  static const List<String> _slots = <String>['فطار', 'غدا', 'سناك', 'عشا'];

  late String _slot =
      _slots.contains(widget.meal?.slot) ? widget.meal!.slot : _slots.first;
  late final TextEditingController _name =
      TextEditingController(text: widget.meal?.name ?? '');
  late final TextEditingController _kcal = TextEditingController(
      text: widget.meal == null ? '' : '${widget.meal!.kcal}');
  late final TextEditingController _note =
      TextEditingController(text: widget.meal?.note ?? '');

  /// The meal's items in grams, as they are typed. A meal can be saved with
  /// none of them: the name alone is the shortcut, not the only way.
  late final List<PlanItem> _items =
      List<PlanItem>.of(widget.meal?.items ?? const <PlanItem>[]);
  final TextEditingController _itemName = TextEditingController();
  final TextEditingController _itemGrams = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _kcal.dispose();
    _note.dispose();
    _itemName.dispose();
    _itemGrams.dispose();
    super.dispose();
  }

  void _addItem() {
    final String name = _itemName.text.trim();
    final double? grams = double.tryParse(_itemGrams.text.trim());
    if (name.isEmpty || grams == null || grams <= 0) {
      return;
    }
    setState(() {
      _items.add(PlanItem(name: name, grams: grams));
      _itemName.clear();
      _itemGrams.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final bool editing = widget.meal != null;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: t.background,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadius.card),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(
          AppSpace.lg,
          AppSpace.md,
          AppSpace.lg,
          AppSpace.lg,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                editing
                    ? 'تعديل وجبة ${widget.day}'
                    : 'وجبة جديدة في ${widget.day}',
                style: AppText.h2(t, size: 16),
              ),
              const SizedBox(height: AppSpace.md),
              Text('الوجبة', style: AppText.caption(t, size: 13)),
              const SizedBox(height: 6),
              Wrap(
                spacing: AppSpace.sm,
                runSpacing: AppSpace.sm,
                children: <Widget>[
                  for (final String slot in _slots)
                    _slotChip(t, slot, slot == _slot),
                ],
              ),
              const SizedBox(height: AppSpace.md),
              AppTextField(
                controller: _name,
                label: 'الأكل',
                hint: 'فراخ مشوية + رز + سلطة',
              ),
              const SizedBox(height: AppSpace.md),
              // The meal in grams: what he is actually going to eat. The
              // name above stays the shortcut for a member who does not weigh.
              Text('المكوّنات بالجرام', style: AppText.caption(t, size: 13)),
              const SizedBox(height: 6),
              if (_items.isNotEmpty) ...<Widget>[
                Wrap(
                  spacing: AppSpace.sm,
                  runSpacing: AppSpace.sm,
                  children: <Widget>[
                    for (final PlanItem item in _items)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: t.surfaceAlt,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              '${item.name} ${plainFigure(item.grams)} جرام',
                              style: AppText.label(t, size: 12),
                            ),
                            const SizedBox(width: 6),
                            GestureDetector(
                              key: Key('plan-item-remove-${item.name}'),
                              onTap: () => setState(() => _items.remove(item)),
                              child: Icon(
                                Icons.close,
                                size: 13,
                                color: t.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpace.sm),
              ],
              Row(
                children: <Widget>[
                  Expanded(
                    child: AppTextField(
                      key: const Key('plan-item-name'),
                      controller: _itemName,
                      label: 'المكوّن',
                      hint: 'شوفان',
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  SizedBox(
                    width: 92,
                    child: AppTextField(
                      key: const Key('plan-item-grams'),
                      controller: _itemGrams,
                      label: 'جرام',
                      hint: '60',
                      keyboardType: const TextInputType.numberWithOptions(),
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  AppButton(
                    key: const Key('plan-item-add'),
                    label: 'ضيف',
                    tone: AppButtonTone.outline,
                    arrow: false,
                    expand: false,
                    onPressed: _addItem,
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.md),
              AppTextField(
                controller: _kcal,
                label: 'السعرات',
                hint: '620',
                keyboardType: const TextInputType.numberWithOptions(),
              ),
              const SizedBox(height: AppSpace.md),
              AppTextField(
                controller: _note,
                label: 'ملاحظة (اختياري)',
                hint: 'لو مش لاقي قريش، زبادي يوناني نفس الحسبة',
                maxLines: 2,
              ),
              const SizedBox(height: AppSpace.md),
              AppButton(
                label: editing ? 'احفظ التعديل' : 'ضيف الوجبة',
                onPressed: () {
                  final int kcal = int.tryParse(_kcal.text.trim()) ?? 0;
                  if (_name.text.trim().isEmpty || kcal <= 0) {
                    return;
                  }
                  Navigator.of(context).pop(
                    _MealDraft(
                      slot: _slot,
                      name: _name.text.trim(),
                      kcal: kcal,
                      note: _note.text,
                      items: List<PlanItem>.unmodifiable(_items),
                    ),
                  );
                },
              ),
              if (editing) ...<Widget>[
                const SizedBox(height: AppSpace.lg),
                Divider(color: t.border, height: 1),
                const SizedBox(height: AppSpace.sm),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(
                      _MealDraft(
                        slot: widget.meal!.slot,
                        name: widget.meal!.name,
                        kcal: widget.meal!.kcal,
                        remove: true,
                      ),
                    ),
                    child: Text(
                      'امسح الوجبة',
                      style: AppText.label(t, size: 13).copyWith(
                        color: t.danger,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _slotChip(AppTokens t, String label, bool selected) {
    return Material(
      color: selected ? t.action : Colors.transparent,
      shape: StadiumBorder(
        side: BorderSide(color: selected ? t.action : t.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => setState(() => _slot = label),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.lg,
            vertical: 9,
          ),
          child: Text(
            label,
            style: AppText.label(t, size: 12.5).copyWith(
              color: selected ? Colors.white : t.text,
            ),
          ),
        ),
      ),
    );
  }
}
