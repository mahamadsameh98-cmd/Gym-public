import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../data/gym_equipment_store.dart';
import '../../data/member_machine_store.dart';
import '../../models/exercise_catalog.dart';
import '../../util/gallery_photo.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import 'exercise_thumb.dart';
import 'machine_sheet.dart';

/// Where a member picks the machine he is training on.
///
/// Two lists and one door of his own: the machines he has already added, his
/// gym's board when the gym wrote one, and «ضيف جهاز باسمه» for a machine
/// nobody has listed — he types the name, says what it works, and photographs
/// it. Choosing anything adds it to his training list under one key, so a
/// machine he took from the gym's board and a machine he typed himself can
/// never become two rows for the same machine: the board row carries its own
/// id, and adopting it twice finds the record he already has.
class MachinePickerScreen extends StatefulWidget {
  const MachinePickerScreen({
    super.key,
    required this.memberId,
    required this.catalog,
    required this.selected,
    required this.onSelect,
    this.machines,
    this.pickPhoto,
  });

  final String memberId;
  final List<CatalogExercise> catalog;

  /// What he already tracks, keyed by the log id he tracks it under.
  final Set<int> selected;

  /// Called with the log id: a library exercise's own id, or a machine's
  /// negative one.
  final Future<void> Function(int logId) onSelect;

  final MemberMachineStore? machines;
  final Future<String?> Function()? pickPhoto;

  @override
  State<MachinePickerScreen> createState() => _MachinePickerScreenState();
}

class _MachinePickerScreenState extends State<MachinePickerScreen> {
  late final MemberMachineStore _machines =
      widget.machines ?? PrefsMemberMachineStore();

  List<MemberMachine> _mine = const <MemberMachine>[];
  Set<int> _tracked = <int>{};
  ExerciseGroup? _only;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tracked = <int>{...widget.selected};
    _load();
  }

  Future<void> _load() async {
    final List<MemberMachine> mine = await _machines.list(widget.memberId);
    if (!mounted) {
      return;
    }
    setState(() {
      _mine = mine;
      _loading = false;
    });
  }

  Future<void> _addOwn() async {
    final MachineDraft? draft = await showMachineSheet(
      context,
      title: 'جهاز عندك',
      pickPhoto: widget.pickPhoto ?? _pickFromGallery,
    );
    if (draft == null || !mounted) {
      return;
    }
    // A save that throws must not look like a save that worked. Everything
    // from the write to the selection is caught, and what the member gets is a
    // sentence with the reason, not a sheet that closes over nothing.
    try {
      final List<MemberMachine> rows = await _machines.add(
        widget.memberId,
        name: draft.name,
        groups: draft.groups,
        load: draft.load,
        photoPath: draft.photoPath,
      );
      if (rows.isEmpty) {
        throw StateError('the machine was not written');
      }
      final String wanted = GymEquipment.nameKey(draft.name);
      final MemberMachine added = rows.firstWhere(
        (MemberMachine m) => GymEquipment.nameKey(m.name) == wanted,
        orElse: () => rows.last,
      );
      await widget.onSelect(added.logId);
      if (!mounted) {
        return;
      }
      setState(() {
        _mine = rows;
        _tracked = <int>{..._tracked, added.logId};
      });
      Navigator.of(context).pop();
    } catch (e) {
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

  /// Camera or gallery, then the file is copied into the app's own folder so
  /// the record's path still points at a photo after a restart.
  Future<String?> _pickFromGallery() async {
    if (!mounted) {
      return null;
    }
    return pickOnePhotoPath(context);
  }

  Future<void> _pickOwn(MemberMachine machine) async {
    await widget.onSelect(machine.logId);
    if (!mounted) {
      return;
    }
    setState(() => _tracked = <int>{..._tracked, machine.logId});
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            const ScreenHeader(
              title: 'أجهزتك',
              subtitle: 'الجهاز اللي بتلعب عليه، بالاسم اللي تعرفه',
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
    final List<Widget> children = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpace.lg, 0, AppSpace.lg, AppSpace.md),
        child: AppButton(
          key: const Key('machine-picker-add-own'),
          label: 'ضيف جهاز باسمه',
          arrow: false,
          onPressed: _addOwn,
        ),
      ),
    ];

    if (_mine.isNotEmpty) {
      children.add(_label(t, 'أجهزتك', 'machine-picker-mine-label'));
      for (final MemberMachine machine in _mine) {
        if (_only != null && !machine.groups.contains(_only)) {
          continue;
        }
        children.add(_ownRow(t, machine));
      }
    }

    if (_mine.isEmpty) {
      children.add(Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text('لسه مفيش أجهزة.',
                  key: const Key('machine-picker-empty'),
                  style: AppText.label(t, size: 14)),
              const SizedBox(height: 6),
              Text(
                'اكتب اسم الجهاز اللي بتلعب عليه، صوّره، وسجّل الوزن اللي عملته. '
                'الأجهزة والصور دي عندك على التليفون، مش بتروح للسيرفر.',
                style: AppText.meta(t, size: 13),
              ),
            ],
          ),
        ),
      ));
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpace.xl),
      children: children,
    );
  }

  Widget _label(AppTokens t, String text, String key) => Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.sm),
        child: Text(text,
            key: Key(key),
            style: AppText.label(t, size: 13).copyWith(color: t.textMuted)),
      );

  Widget _ownRow(AppTokens t, MemberMachine machine) {
    final bool tracked = _tracked.contains(machine.logId);
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
      child: SurfaceCard(
        key: Key('machine-picker-own-${machine.id}'),
        onTap: tracked ? null : () => _pickOwn(machine),
        child: Row(
          children: <Widget>[
            _photo(t, machine.photoPath, 'machine-picker-own-thumb-${machine.id}'),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(machine.name, style: AppText.label(t, size: 14)),
                  Text(
                    '${machine.groups.map((ExerciseGroup g) => g.ar).join('، ')} · ${machine.load.short}',
                    style: AppText.meta(t, size: 12),
                  ),
                ],
              ),
            ),
            if (tracked)
              Text('في تمارينك',
                  key: Key('machine-picker-tracked-${machine.id}'),
                  style: AppText.meta(t, size: 12))
            else
              Text('ضيفه',
                  style: AppText.meta(t, size: 13).copyWith(color: t.action)),
          ],
        ),
      ),
    );
  }

  Widget _photo(AppTokens t, String? path, String key) {
    if (path != null && path.isNotEmpty) {
      final File file = File(path);
      if (file.existsSync()) {
        return ClipRRect(
          borderRadius: AppRadius.smAll,
          child: Image.file(file,
              key: Key(key), width: 44, height: 44, fit: BoxFit.cover),
        );
      }
    }
    return ExerciseThumb(path: null, size: 44, keyPrefix: key);
  }
}
