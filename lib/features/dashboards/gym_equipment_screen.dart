import 'dart:io';

import 'package:flutter/material.dart';

import '../../data/gym_equipment_store.dart';
import '../../models/exercise_catalog.dart';
import '../../util/gallery_photo.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../progress/exercise_thumb.dart';
import '../progress/machine_sheet.dart';

/// The gym's equipment board, as its owner writes it.
///
/// He types the machine's name himself — Arabic or English, whatever he calls
/// it — says which muscles it works, says how a number on it reads, and
/// photographs it in his gym. The library is one shortcut among those, never a
/// gate: a machine the library has never heard of is still a machine in his
/// gym.
class GymEquipmentScreen extends StatefulWidget {
  const GymEquipmentScreen({
    super.key,
    required this.gymId,
    this.store,
    this.catalog,
    this.pickPhoto,
  });

  final String gymId;

  /// Injectable for tests and for the server store that replaces the device.
  final GymEquipmentStore? store;

  /// The library, used only when he asks for it.
  final Future<List<CatalogExercise>>? catalog;

  /// Returns a path to his photo, or null when he backs out.
  final Future<String?> Function()? pickPhoto;

  @override
  State<GymEquipmentScreen> createState() => _GymEquipmentScreenState();
}

class _GymEquipmentScreenState extends State<GymEquipmentScreen> {
  late final GymEquipmentStore _store = widget.store ?? PrefsGymEquipmentStore();

  List<CatalogExercise> _catalog = const <CatalogExercise>[];
  List<GymEquipment> _rows = const <GymEquipment>[];
  bool _loading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final List<GymEquipment> rows = await _store.list(widget.gymId);
      // The library is read only when the board needs it: a machine linked to
      // an exercise shows the library drawing until the owner photographs it,
      // and a board written entirely by typing needs no library at all.
      if (rows.any((GymEquipment e) => e.exerciseId != null)) {
        await _library();
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _rows = rows;
        _loading = false;
        _error = '';
      });
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _error = 'مش قادرين نقرا أجهزة الجيم دلوقتي.';
      });
    }
  }

  /// The library is read the first time he asks for it, not before: a board
  /// that is written by typing a name never needs the 329 exercises.
  Future<List<CatalogExercise>> _library() async {
    if (_catalog.isNotEmpty) {
      return _catalog;
    }
    final List<CatalogExercise> loaded =
        await (widget.catalog ?? CatalogExercise.loadAll());
    if (mounted) {
      setState(() => _catalog = loaded);
    }
    return loaded;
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

  String _name(GymEquipment item) {
    if (item.name.trim().isNotEmpty) {
      return item.name.trim();
    }
    return _exercise(item.exerciseId)?.name ?? 'جهاز';
  }

  Future<String?> _takePhotoPath() async {
    try {
      final Future<String?> Function() pick =
          widget.pickPhoto ?? _askForPhoto;
      return await pick();
    } on Object {
      return null;
    }
  }

  /// Camera or gallery, then the file is copied into the app's own folder so
  /// the record's path still points at a photo after a restart.
  Future<String?> _askForPhoto() async {
    if (!mounted) {
      return null;
    }
    return pickOnePhotoPath(context);
  }

  /// Add: type the name, or start from a library exercise when it has one.
  Future<void> _add() async {
    final AppTokens t = TokensScope.of(context);
    final String? door = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: t.surface,
      builder: (BuildContext sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
              AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('إضافة جهاز', style: AppText.label(t, size: 15)),
              const SizedBox(height: AppSpace.sm),
              AppButton(
                key: const Key('equipment-add-typed'),
                label: 'أكتب اسم الجهاز',
                arrow: false,
                onPressed: () => Navigator.of(sheet).pop('typed'),
              ),
              const SizedBox(height: AppSpace.sm),
              AppButton(
                key: const Key('equipment-add-library'),
                label: 'من مكتبة التمارين',
                tone: AppButtonTone.outline,
                arrow: false,
                onPressed: () => Navigator.of(sheet).pop('library'),
              ),
            ],
          ),
        ),
      ),
    );
    if (door == null || !mounted) {
      return;
    }

    String startName = '';
    List<ExerciseGroup> startGroups = const <ExerciseGroup>[];
    int? linked;
    if (door == 'library') {
      final List<CatalogExercise> library = await _library();
      if (!mounted) {
        return;
      }
      final CatalogExercise? chosen =
          await showModalBottomSheet<CatalogExercise>(
        context: context,
        isScrollControlled: true,
        backgroundColor: t.surface,
        builder: (BuildContext context) => _ExerciseSheet(catalog: library),
      );
      if (chosen == null || !mounted) {
        return;
      }
      linked = chosen.id;
      startName = chosen.name;
      startGroups = <ExerciseGroup>[chosen.group];
    }

    final MachineDraft? draft = await showMachineSheet(
      context,
      title: 'جهاز جديد',
      name: startName,
      groups: startGroups,
      exerciseId: linked,
      pickPhoto: _takePhotoPath,
      showLoad: false,
    );
    if (draft == null || !mounted) {
      return;
    }
    try {
      final List<GymEquipment> rows = await _store.add(
        widget.gymId,
        name: draft.name,
        groups: draft.groups,
        load: draft.load,
        exerciseId: draft.exerciseId ?? linked,
        photoPath: draft.photoPath,
      );
      if (!mounted) {
        return;
      }
      setState(() => _rows = rows);
    } catch (e) {
      // A write that throws must not look like a write that worked.
      debugPrint('Machine save failed: $e');
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text('الجهاز ما اتحفظش. جرّب تاني، ولو نفس الحكاية اقفل '
              'الصفحة وافتحها من جديد.'),
        ),
      );
    }
  }

  Future<void> _edit(GymEquipment item) async {
    final AppTokens t = TokensScope.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: t.surface,
      builder: (BuildContext sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
              AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(_name(item), style: AppText.label(t, size: 15)),
              const SizedBox(height: AppSpace.xs),
              Text(
                'بيشتغل على: ${item.groups.map((ExerciseGroup g) => g.ar).join('، ')}',
                key: const Key('equipment-sheet-groups'),
                style: AppText.meta(t, size: 13),
              ),
              const SizedBox(height: AppSpace.md),
              AppButton(
                key: const Key('equipment-edit-sections'),
                label: 'الاسم والعضلات',
                tone: AppButtonTone.outline,
                arrow: false,
                onPressed: () async {
                  Navigator.of(sheet).pop();
                  final MachineDraft? draft = await showMachineSheet(
                    context,
                    title: 'الجهاز ده',
                    name: _name(item),
                    groups: item.groups,
                    load: item.load,
                    photoPath: item.photoPath,
                    exerciseId: item.exerciseId,
                    pickPhoto: _takePhotoPath,
                    showLoad: false,
                  );
                  if (draft == null || !mounted) {
                    return;
                  }
                  await _store.rename(widget.gymId, item.id, draft.name);
                  if (draft.photoPath != null) {
                    await _store.setPhoto(
                        widget.gymId, item.id, draft.photoPath);
                  }
                  final List<GymEquipment> rows = await _store.setGroups(
                      widget.gymId, item.id, draft.groups);
                  if (mounted) {
                    setState(() => _rows = rows);
                  }
                },
              ),
              const SizedBox(height: AppSpace.sm),
              AppButton(
                key: const Key('equipment-remove'),
                label: 'امسح الجهاز',
                tone: AppButtonTone.destructive,
                arrow: false,
                onPressed: () async {
                  Navigator.of(sheet).pop();
                  final List<GymEquipment> rows =
                      await _store.remove(widget.gymId, item.id);
                  if (mounted) {
                    setState(() => _rows = rows);
                  }
                },
              ),
            ],
          ),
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
        child: Column(
          children: <Widget>[
            ScreenHeader(
              title: 'أجهزة الجيم',
              subtitle: _loading
                  ? null
                  : (_rows.isEmpty ? 'لسه مفيش أجهزة' : '${_rows.length} جهاز'),
            ),
            Expanded(child: _body(t)),
          ],
        ),
      ),
    );
  }

  Widget _body(AppTokens t) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error.isNotEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: Text(_error,
              key: const Key('equipment-error'),
              style: AppText.meta(t, size: 13)),
        ),
      );
    }
    final List<Widget> children = <Widget>[];
    if (_rows.isEmpty) {
      children.add(Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.md),
        child: SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('لسه مفيش أجهزة مسجلة.',
                  key: const Key('equipment-empty'),
                  style: AppText.label(t, size: 14)),
              const SizedBox(height: 6),
              Text(
                'اكتب اسم أول جهاز عندك، حدد هو بيشتغل على أنهي عضلات، وصوّره. '
                'الأجهزة دي بتترفع وتظهر لأي حد يفتح قسم الأجهزة على صفحة الجيم. '
                'اللاعب بيشوفها، ومش بيسجّل منها حاجة.',
                style: AppText.meta(t, size: 13),
              ),
            ],
          ),
        ),
      ));
    }
    for (final ExerciseGroup group in ExerciseGroup.values) {
      final List<GymEquipment> inGroup = <GymEquipment>[
        for (final GymEquipment e in _rows)
          if (e.groups.contains(group)) e,
      ];
      if (inGroup.isEmpty) {
        continue;
      }
      children.add(Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.sm),
        child: Text(
          '${group.ar} · ${inGroup.length}',
          key: Key('equipment-group-${group.key}'),
          style: AppText.label(t, size: 13).copyWith(color: t.textMuted),
        ),
      ));
      for (final GymEquipment item in inGroup) {
        children.add(_row(t, item, group));
      }
    }
    children.add(Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.xxl),
      child: AppButton(
        key: const Key('equipment-add'),
        label: 'إضافة جهاز',
        arrow: false,
        onPressed: _add,
      ),
    ));
    return ListView(children: children);
  }

  /// The other sections this machine also belongs to, so a row under «الصدر»
  /// says it is also a shoulder machine instead of repeating the section it is
  /// already filed under.
  List<String> _others(GymEquipment item, ExerciseGroup group) => <String>[
        for (final ExerciseGroup g in item.groups)
          if (g != group) g.ar,
      ];

  Widget _row(AppTokens t, GymEquipment item, ExerciseGroup group) {
    final CatalogExercise? exercise = _exercise(item.exerciseId);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
      child: SurfaceCard(
        key: Key('equipment-row-${item.id}-${group.key}'),
        onTap: () => _edit(item),
        child: Row(
          children: <Widget>[
            _photo(item, exercise),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(_name(item),
                      key: Key('equipment-row-name-${item.id}'),
                      style: AppText.label(t, size: 14)),
                  if (_others(item, group).isNotEmpty)
                    Text(
                      'وكمان ${_others(item, group).join('، ')}',
                      key: Key('equipment-row-also-${item.id}-${group.key}'),
                      style: AppText.meta(t, size: 13),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// His own photo when he has one, the library drawing when he linked one and
  /// has no photo, and a plain frame otherwise.
  Widget _photo(GymEquipment item, CatalogExercise? exercise) {
    final String? path = item.photoPath;
    if (path != null && path.isNotEmpty) {
      final File file = File(path);
      if (file.existsSync()) {
        return ClipRRect(
          borderRadius: AppRadius.smAll,
          child: Image.file(
            file,
            key: Key('equipment-photo-${item.id}'),
            width: 48,
            height: 48,
            fit: BoxFit.cover,
          ),
        );
      }
    }
    return ExerciseThumb(
      path: exercise?.image,
      size: 48,
      keyPrefix: 'equipment-thumb-${item.id}',
    );
  }
}

/// The library, as a list he may pick one machine from.
class _ExerciseSheet extends StatefulWidget {
  const _ExerciseSheet({required this.catalog});

  final List<CatalogExercise> catalog;

  @override
  State<_ExerciseSheet> createState() => _ExerciseSheetState();
}

class _ExerciseSheetState extends State<_ExerciseSheet> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(CatalogExercise e) {
    final String q = _query.trim().toLowerCase();
    if (q.isEmpty) {
      return true;
    }
    return e.name.contains(q) || e.nameEn.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final List<CatalogExercise> shown =
        widget.catalog.where(_matches).toList(growable: false);
    final List<Widget> rows = <Widget>[];
    for (final ExerciseGroup group in ExerciseGroup.values) {
      final List<CatalogExercise> inGroup = <CatalogExercise>[
        for (final CatalogExercise e in shown)
          if (e.group == group) e,
      ];
      if (inGroup.isEmpty) {
        continue;
      }
      rows.add(Padding(
        padding: const EdgeInsets.fromLTRB(0, AppSpace.md, 0, AppSpace.sm),
        child: Text('${group.ar} · ${inGroup.length}',
            style: AppText.label(t, size: 13).copyWith(color: t.textMuted)),
      ));
      for (final CatalogExercise e in inGroup) {
        rows.add(InkWell(
          key: Key('equipment-pick-${e.id}'),
          onTap: () => Navigator.of(context).pop(e),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: <Widget>[
                ExerciseThumb(
                    path: e.image,
                    size: 40,
                    keyPrefix: 'equipment-pick-thumb-${e.id}'),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Text(e.name, style: AppText.body(t, size: 14)),
                ),
              ],
            ),
          ),
        ));
      }
    }
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.75,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text('من المكتبة', style: AppText.label(t, size: 15)),
                  const SizedBox(height: AppSpace.sm),
                  TextField(
                    key: const Key('equipment-search'),
                    controller: _search,
                    style: AppText.body(t, size: 14),
                    decoration:
                        const InputDecoration(hintText: 'دوّر على الجهاز'),
                    onChanged: (String value) => setState(() => _query = value),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg, 0, AppSpace.lg, AppSpace.lg),
                children: rows.isEmpty
                    ? <Widget>[
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpace.md),
                          child: Text('مفيش جهاز بالاسم ده.',
                              key: const Key('equipment-search-empty'),
                              style: AppText.meta(t, size: 13)),
                        ),
                      ]
                    : rows,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
