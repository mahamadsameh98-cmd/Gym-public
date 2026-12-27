import 'package:flutter/material.dart';

import '../../data/member_machine_store.dart';
import '../../data/training/lift_log_store.dart';
import '../../data/training/weight_unit.dart';
import '../../models/exercise_catalog.dart';
import '../../models/wger_exercise.dart';
import '../../models/lift_log.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import 'exercise_log_screen.dart';
import 'gym_equipment_picker_screen.dart';
import 'exercise_thumb.dart';
import 'exercise_picker_screen.dart';

/// «تماريني»: the weights he lifts, kept apart from his body weight.
///
/// This is his own list. It needs no gym, no subscription and no network: he
/// picks an exercise from the library, it sits here under its muscle group with
/// the last weight he lifted on it, and every new weight is a new record.
/// Nothing on this screen is a body measurement, and nothing here is scored.
class MyExercisesScreen extends StatefulWidget {
  const MyExercisesScreen({
    super.key,
    required this.memberId,
    this.store,
    this.catalog,
    this.machines,
  });

  final String memberId;

  /// Injected by tests; the device store otherwise.
  final LiftLogStore? store;

  /// Injected by tests; the asset library otherwise.
  final Future<List<CatalogExercise>>? catalog;

  /// Where his own machines live; the device store otherwise.
  final MemberMachineStore? machines;

  @override
  State<MyExercisesScreen> createState() => _MyExercisesScreenState();
}

class _MyExercisesScreenState extends State<MyExercisesScreen> {
  late final LiftLogStore _store = widget.store ?? PrefsLiftLogStore();
  late final Future<List<CatalogExercise>> _catalogFuture =
      widget.catalog ?? CatalogExercise.loadAll();
  late final MemberMachineStore _machines =
      widget.machines ?? PrefsMemberMachineStore();

  final WeightUnitStore _units = WeightUnitStore();

  List<CatalogExercise> _catalog = const <CatalogExercise>[];
  Set<int> _selected = <int>{};
  WeightUnit _unit = WeightUnit.kg;
  Map<int, List<LiftEntry>> _byExercise = <int, List<LiftEntry>>{};
  List<MemberMachine> _own = const <MemberMachine>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final List<CatalogExercise> catalog = await _catalogFuture;
    final Set<int> selected = await _store.selected(widget.memberId);
    final WeightUnit unit = await _units.read();
    final List<MemberMachine> own = await _machines.list(widget.memberId);
    final List<LiftEntry> entries = await _store.entries(widget.memberId);
    final Map<int, List<LiftEntry>> grouped = <int, List<LiftEntry>>{};
    for (final LiftEntry entry in entries) {
      grouped.putIfAbsent(entry.exerciseId, () => <LiftEntry>[]).add(entry);
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _catalog = catalog;
      _selected = selected;
      _unit = unit;
      _own = own;
      _byExercise = grouped;
      _loading = false;
    });
  }

  /// Switching the unit changes how every number is written, never what is
  /// stored: the record keeps its kilograms.
  Future<void> _flipUnit() async {
    final WeightUnit next =
        _unit == WeightUnit.kg ? WeightUnit.lb : WeightUnit.kg;
    await _units.write(next);
    if (mounted) {
      setState(() => _unit = next);
    }
  }

  /// The machine he keeps under this log id, when it is one of his own.
  MemberMachine? _machine(int id) {
    for (final MemberMachine m in _own) {
      if (m.logId == id) {
        return m;
      }
    }
    return null;
  }

  /// A library exercise, or one of his own machines wearing the same shape so
  /// the list and the log do not need two of everything. A machine carries its
  /// own load convention and its own name, and no library id.
  CatalogExercise? _exercise(int id) {
    for (final CatalogExercise e in _catalog) {
      if (e.id == id) {
        return e;
      }
    }
    final MemberMachine? machine = _machine(id);
    if (machine == null) {
      return null;
    }
    return CatalogExercise(
      id: machine.logId,
      nameEn: '',
      nameAr: machine.name,
      group: machine.groups.first,
      category: '',
      equipment: const <String>[],
      load: machine.load,
      credit: ExerciseCredit.fromJson(const <String, dynamic>{}),
      image: null,
    );
  }

  /// His machines, his gym's board, and a door to type one himself.
  Future<void> _addMachines() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => MachinePickerScreen(
          memberId: widget.memberId,
          catalog: _catalog,
          selected: _selected,
          machines: _machines,
          onSelect: (int logId) => _store.select(widget.memberId, logId),
        ),
      ),
    );
    await _load();
  }

  Future<void> _addExercises() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => ExercisePickerScreen(
          catalog: _catalog,
          selected: _selected,
          onSelect: (int id) => _store.select(widget.memberId, id),
        ),
      ),
    );
    await _load();
  }

  Future<void> _open(CatalogExercise exercise) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => ExerciseLogScreen(
          memberId: widget.memberId,
          exercise: exercise,
          store: _store,
          unit: _unit,
          photoPath: _machine(exercise.id)?.photoPath,
        ),
      ),
    );
    await _load();
  }

  Future<void> _remove(CatalogExercise exercise) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('تشيله من قائمتك؟'),
        content: Text(
            '«${exercise.name}» هيتشال من قائمتك، وكل الأوزان اللي سجلتها عليه هتفضل محفوظة.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            key: const Key('exercise-remove-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('شيله'),
          ),
        ],
      ),
    );
    if (ok != true) {
      return;
    }
    await _store.unselect(widget.memberId, exercise.id);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            ScreenHeader(
              title: 'تماريني',
              subtitle: 'الوزن اللي بتلعبه على كل تمرين، مش وزن جسمك',
              trailing: TextButton(
                key: const Key('my-exercises-unit'),
                onPressed: _flipUnit,
                child: Text(
                  _unit == WeightUnit.kg ? 'كجم / باوند' : 'باوند / كجم',
                  style: AppText.caption(t, size: 12)
                      .copyWith(color: t.action),
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      key: const Key('my-exercises-list'),
                      padding: const EdgeInsets.fromLTRB(
                          AppSpace.lg, 0, AppSpace.lg, AppSpace.xl),
                      children: <Widget>[
                        if (_selected.isEmpty)
                          _empty(t)
                        else
                          ..._groups(t),
                        const SizedBox(height: AppSpace.sm),
                        AppButton(
                          key: const Key('my-exercises-add'),
                          label: 'إضافة تمرين',
                          tone: AppButtonTone.outline,
                          onPressed: _addExercises,
                        ),
                        // His own machines, his gym's board, or a name he
                        // types himself — one door, for every member.
                        const SizedBox(height: AppSpace.sm),
                        AppButton(
                          key: const Key('my-exercises-add-machine'),
                          label: 'إضافة جهاز',
                          tone: AppButtonTone.outline,
                          onPressed: _addMachines,
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _groups(AppTokens t) {
    final List<Widget> out = <Widget>[];
    for (final ExerciseGroup group in ExerciseGroup.values) {
      final List<CatalogExercise> inGroup = <CatalogExercise>[
        for (final int id in _selected)
          if (_exercise(id) != null && _exercise(id)!.group == group)
            _exercise(id)!,
      ];
      if (inGroup.isEmpty) {
        continue;
      }
      inGroup.sort((CatalogExercise a, CatalogExercise b) =>
          a.name.compareTo(b.name));
      out.add(Padding(
        padding: const EdgeInsets.fromLTRB(0, AppSpace.md, 0, AppSpace.sm),
        child: Text(
          '${group.ar} · ${inGroup.length}',
          key: Key('my-exercises-group-${group.key}'),
          style: AppText.label(t, size: 13).copyWith(color: t.textMuted),
        ),
      ));
      for (final CatalogExercise e in inGroup) {
        out.add(Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.sm),
          child: _card(t, e),
        ));
      }
    }
    return out;
  }

  Widget _empty(AppTokens t) => SurfaceCard(
        key: const Key('my-exercises-empty'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('ابدأ بتمرين واحد', style: AppText.title(t, size: 17)),
            const SizedBox(height: 4),
            Text(
              'اضغط «إضافة تمرين» واختار من المكتبة. بعدها بتسجّل الوزن والمجموعات والتكرارات، '
              'وكل مرة جديدة بتتسجل لوحدها وتفضل في السجل.',
              style: AppText.body(t, size: 14),
            ),
          ],
        ),
      );

  Widget _card(AppTokens t, CatalogExercise e) {
    final List<LiftEntry> history = _byExercise[e.id] ?? const <LiftEntry>[];
    final LiftEntry? last = history.isEmpty ? null : history.first;
    final List<LiftEntry> withWeight = <LiftEntry>[
      for (final LiftEntry row in history)
        if (row.weightKg != null) row,
    ];
    final LiftEntry? best = withWeight.isEmpty
        ? null
        : withWeight.reduce((LiftEntry a, LiftEntry b) =>
            (b.weightKg ?? 0) > (a.weightKg ?? 0) ? b : a);
    return SurfaceCard(
      key: Key('my-exercise-${e.id}'),
      padding: const EdgeInsets.all(AppSpace.md),
      onTap: () => _open(e),
      child: Row(
        children: <Widget>[
          ExerciseThumb(
            path: e.image,
            size: 48,
            keyPrefix: 'my-exercise-image-${e.id}',
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(e.name, style: AppText.label(t, size: 15)),
                const SizedBox(height: 2),
                Text(
                  last == null
                      ? 'لسه مفيش تسجيل'
                      : last.weightKg == null
                          ? '${ltr('${last.reps}')} عدّة · ${shortDate(last.at)}'
                          : 'آخر وزن ${formatWeight(last.weightKg!, _unit)} · ${shortDate(last.at)}',
                  key: Key('my-exercise-last-${e.id}'),
                  style: AppText.caption(t, size: 12),
                ),
                // The record is shown once: the personal best gets its own line
                // only when it is a different number from the last one.
                if (last != null &&
                    last.weightKg != null &&
                    best != null &&
                    best.weightKg != last.weightKg)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      'أعلى وزن ${formatWeight(best.weightKg!, _unit)}'
                      '${best.at == last.at ? '' : ' · ${shortDate(best.at)}'}',
                      key: Key('my-exercise-best-${e.id}'),
                      style: AppText.caption(t, size: 12)
                          .copyWith(color: t.action),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            key: Key('my-exercise-remove-${e.id}'),
            tooltip: 'شيله من قائمتي',
            icon: Icon(Icons.remove_circle_outline,
                size: 20, color: t.textMuted),
            onPressed: () => _remove(e),
          ),
        ],
      ),
    );
  }
}
