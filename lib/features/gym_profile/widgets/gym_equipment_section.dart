import 'dart:io';

import 'package:flutter/material.dart';

import '../../../data/gym_equipment_store.dart';
import '../../../models/exercise_catalog.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';
import '../../../widgets/screen_header.dart';
import '../../../widgets/surface_card.dart';
import '../../progress/exercise_thumb.dart';

/// What the gym says it has, on its public page.
///
/// The member opens it and sees every machine, or narrows it to one muscle:
/// «الصدر» shows what he can train chest with. A machine that works on three
/// muscles is one row shown in three sections, because it is one machine. The
/// gym's own photo is used when it has one, the library drawing otherwise.
///
/// A gym that has not written its board shows no section at all rather than an
/// empty one, and no filter row with nothing behind it.
class GymEquipmentSection extends StatefulWidget {
  const GymEquipmentSection({
    super.key,
    required this.gymId,
    this.store,
    this.catalog,
    this.isOwner = false,
  });

  final String gymId;
  final GymEquipmentStore? store;
  final Future<List<CatalogExercise>>? catalog;

  /// The gym's own owner, who always sees his board even when it is not yet
  /// shown to members.
  final bool isOwner;

  @override
  State<GymEquipmentSection> createState() => _GymEquipmentSectionState();
}

class _GymEquipmentSectionState extends State<GymEquipmentSection> {
  late final GymEquipmentStore _store = widget.store ?? PrefsGymEquipmentStore();

  List<GymEquipment> _rows = const <GymEquipment>[];
  List<CatalogExercise> _catalog = const <CatalogExercise>[];
  ExerciseGroup? _only;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final Future<List<CatalogExercise>> catalog =
        widget.catalog ?? CatalogExercise.loadAll();
    try {
      final List<CatalogExercise> library = await catalog;
      final List<GymEquipment> rows = await _store.list(widget.gymId);
      if (!mounted) {
        return;
      }
      setState(() {
        _catalog = library;
        _rows = rows;
        _loaded = true;
      });
    } on Object {
      if (mounted) {
        setState(() => _loaded = true);
      }
    }
  }

  CatalogExercise? _exercise(int? id) {
    if (id == null) {
      return null;
    }
    for (final CatalogExercise e in _catalog) {
      if (e.id == id) {
        return e;
      }
    }
    return null;
  }

  /// The sections this gym actually has something under, in the library's
  /// order, so the filter row never offers an empty result.
  List<ExerciseGroup> get _sections => <ExerciseGroup>[
        for (final ExerciseGroup g in ExerciseGroup.values)
          if (_rows.any((GymEquipment e) => e.groups.contains(g))) g,
      ];

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    if (!_loaded || _rows.isEmpty) {
      return const SizedBox.shrink();
    }
    // The open question, in one place: until it is answered, the board is
    // public. Flip the switch in the store and only the owner sees it.
    if (!gymEquipmentVisibleToMembers && !widget.isOwner) {
      return const SizedBox.shrink();
    }
    final List<Widget> body = <Widget>[];
    for (final ExerciseGroup group in ExerciseGroup.values) {
      if (_only != null && _only != group) {
        continue;
      }
      final List<GymEquipment> inGroup = <GymEquipment>[
        for (final GymEquipment e in _rows)
          if (e.groups.contains(group)) e,
      ];
      if (inGroup.isEmpty) {
        continue;
      }
      body.add(Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.sm),
        child: Text(
          '${group.ar} · ${inGroup.length}',
          key: Key('gym-equipment-group-${group.key}'),
          style: AppText.label(t, size: 13).copyWith(color: t.textMuted),
        ),
      ));
      for (final GymEquipment item in inGroup) {
        body.add(_row(t, item, group));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(
          title: 'الأجهزة',
          meta: '${_rows.length} جهاز',
        ),
        _filters(t),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
          child: Column(children: body),
        ),
      ],
    );
  }

  Widget _filters(AppTokens t) {
    final List<ExerciseGroup> sections = _sections;
    if (sections.length < 2) {
      return const SizedBox.shrink();
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(
          AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
      child: Row(
        children: <Widget>[
          _Chip(
            key: const Key('gym-equipment-filter-all'),
            label: 'الكل',
            on: _only == null,
            onTap: () => setState(() => _only = null),
          ),
          for (final ExerciseGroup g in sections) ...<Widget>[
            const SizedBox(width: AppSpace.sm),
            _Chip(
              key: Key('gym-equipment-filter-${g.key}'),
              label: g.ar,
              on: _only == g,
              onTap: () => setState(() => _only = _only == g ? null : g),
            ),
          ],
        ],
      ),
    );
  }

  /// The owner's photo of his own machine when he took one, the library drawing
  /// when he linked one and has no photo, a plain frame otherwise.
  Widget _photo(GymEquipment item, CatalogExercise? exercise) {
    final String? path = item.photoPath;
    if (path != null && path.isNotEmpty) {
      final File file = File(path);
      if (file.existsSync()) {
        return ClipRRect(
          borderRadius: AppRadius.smAll,
          child: Image.file(
            file,
            key: Key('gym-equipment-photo-${item.id}'),
            width: 44,
            height: 44,
            fit: BoxFit.cover,
          ),
        );
      }
    }
    return ExerciseThumb(
      path: exercise?.image,
      size: 44,
      keyPrefix: 'gym-equipment-thumb-${item.id}',
    );
  }

  Widget _row(AppTokens t, GymEquipment item, ExerciseGroup group) {
    final CatalogExercise? exercise = _exercise(item.exerciseId);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: SurfaceCard(
        key: Key('gym-equipment-${item.id}-${group.key}'),
        child: Row(
          children: <Widget>[
            _photo(item, exercise),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Text(
                item.name.trim().isNotEmpty
                    ? item.name
                    : (exercise?.name ?? 'جهاز'),
                key: Key('gym-equipment-name-${item.id}'),
                style: AppText.label(t, size: 14),
              ),
            ),
            if (item.groups.length > 1)
              Text(
                '${item.groups.length} عضلات',
                style: AppText.meta(t, size: 12),
              ),
          ],
        ),
      ),
    );
  }
}

/// A filter chip: emerald when it is the one being shown, a hairline otherwise.
class _Chip extends StatelessWidget {
  const _Chip({super.key, required this.label, required this.on, required this.onTap});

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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: on ? t.action : t.surface,
          borderRadius: AppRadius.pillAll,
          border: Border.all(color: on ? t.action : t.border),
        ),
        child: Text(
          label,
          style: AppText.meta(t, size: 13)
              .copyWith(color: on ? t.onAction : t.text),
        ),
      ),
    );
  }
}
