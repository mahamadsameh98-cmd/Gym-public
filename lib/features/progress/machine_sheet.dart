import 'dart:io';

import 'package:flutter/material.dart';

import '../../models/exercise_catalog.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import 'exercise_thumb.dart';

/// What somebody typed about one machine, before it is saved.
class MachineDraft {
  const MachineDraft({
    required this.name,
    required this.groups,
    required this.load,
    this.photoPath,
    this.exerciseId,
  });

  final String name;
  final List<ExerciseGroup> groups;
  final LiftLoad load;
  final String? photoPath;
  final int? exerciseId;
}

/// One sheet, two owners.
///
/// A gym owner filing a machine on his board and a member filing one for
/// himself are doing the same thing: naming it in their own words, saying which
/// muscles it works, saying how a number on it reads, and photographing it in
/// the gym so the card is the machine they were standing at. The library is an
/// optional link, never the way in.
///
/// It refuses to save without a name and at least one section, because a
/// machine with neither is not browsable by anybody.
Future<MachineDraft?> showMachineSheet(
  BuildContext context, {
  required String title,
  String name = '',
  List<ExerciseGroup> groups = const <ExerciseGroup>[],
  LiftLoad load = LiftLoad.stack,
  String? photoPath,
  int? exerciseId,
  Future<String?> Function()? pickPhoto,
  bool showLoad = true,
}) {
  final AppTokens t = TokensScope.of(context);
  return showModalBottomSheet<MachineDraft>(
    context: context,
    isScrollControlled: true,
    backgroundColor: t.surface,
    builder: (BuildContext sheet) => _MachineSheet(
      title: title,
      name: name,
      groups: groups,
      load: load,
      photoPath: photoPath,
      exerciseId: exerciseId,
      pickPhoto: pickPhoto,
      showLoad: showLoad,
    ),
  );
}

/// The sheet as a widget with its own state.
///
/// It used to be a `StatefulBuilder` over a controller built outside it, and a
/// member on a real phone typed his machine's name into a box that stayed
/// empty: the save button never lit, the sheet said «اكتب اسم الجهاز» under a
/// name he had already written. A controller owned by a widget's state cannot
/// be rebuilt out from under the field, the field is focused when the sheet
/// opens so the keyboard is already there, and every keystroke rebuilds the
/// button from the text the field actually holds.
class _MachineSheet extends StatefulWidget {
  const _MachineSheet({
    required this.title,
    required this.name,
    required this.groups,
    required this.load,
    required this.photoPath,
    required this.exerciseId,
    required this.pickPhoto,
    required this.showLoad,
  });

  final String title;
  final String name;
  final List<ExerciseGroup> groups;
  final LiftLoad load;
  final String? photoPath;
  final int? exerciseId;
  final Future<String?> Function()? pickPhoto;
  final bool showLoad;

  @override
  State<_MachineSheet> createState() => _MachineSheetState();
}

class _MachineSheetState extends State<_MachineSheet> {
  late final TextEditingController _name =
      TextEditingController(text: widget.name);
  late final Set<ExerciseGroup> _chosen = <ExerciseGroup>{...widget.groups};
  late LiftLoad _load = widget.load;
  String? _photo;
  final FocusNode _focus = FocusNode();
  final GlobalKey _fieldKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _photo = widget.photoPath;
    // The keyboard is asked for when the sheet opens, not when the member
    // finds the box: a sheet that looks ready for a name and does nothing when
    // he types is the bug this whole widget exists to prevent.
    _focus.addListener(_keepFieldInView);
  }

  @override
  void dispose() {
    _focus.removeListener(_keepFieldInView);
    _focus.dispose();
    _name.dispose();
    super.dispose();
  }

  void _keepFieldInView() {
    if (!_focus.hasFocus) {
      return;
    }
    final BuildContext? ctx = _fieldKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 150));
    }
  }

  bool get _ready => _name.text.trim().isNotEmpty && _chosen.isNotEmpty;

  /// Whether a tap on save has already been answered with what is missing.
  bool _triedToSave = false;

  void _save() {
    final String typed = _name.text.trim();
    if (typed.isEmpty || _chosen.isEmpty) {
      setState(() => _triedToSave = true);
      final String missing = typed.isEmpty && _chosen.isEmpty
          ? 'اكتب اسم الجهاز واختار عضلة واحدة على الأقل.'
          : (typed.isEmpty
              ? 'اكتب اسم الجهاز الأول.'
              : 'اختار عضلة واحدة على الأقل.');
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(missing)),
      );
      return;
    }
    Navigator.of(context).pop(MachineDraft(
      name: typed,
      groups: _chosen.toList(growable: false),
      load: _load,
      photoPath: _photo,
      exerciseId: widget.exerciseId,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
              AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(widget.title, style: AppText.label(t, size: 15)),
              const SizedBox(height: AppSpace.sm),
              KeyedSubtree(
                key: _fieldKey,
                child: TextField(
                key: const Key('machine-name'),
                controller: _name,
                focusNode: _focus,
                autofocus: true,
                style: AppText.body(t, size: 14),
                textDirection: TextDirection.rtl,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  hintText: 'اسم الجهاز، بالعربي أو الإنجليزي',
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => setState(() {}),
                ),
              ),
              const SizedBox(height: AppSpace.md),
              Text('بيشتغل على أنهي عضلات؟ اختار واحدة على الأقل.',
                  style: AppText.meta(t, size: 13)),
              const SizedBox(height: AppSpace.sm),
              Wrap(
                spacing: AppSpace.sm,
                runSpacing: AppSpace.sm,
                children: <Widget>[
                  for (final ExerciseGroup g in ExerciseGroup.values)
                    _Chip(
                      key: Key('machine-section-${g.key}'),
                      label: g.ar,
                      on: _chosen.contains(g),
                      onTap: () => setState(() {
                        if (_chosen.contains(g)) {
                          _chosen.remove(g);
                        } else {
                          _chosen.add(g);
                        }
                      }),
                    ),
                ],
              ),
              if (widget.showLoad) ...<Widget>[
                const SizedBox(height: AppSpace.md),
                Text('الرقم بيتقاس إزاي على الجهاز ده؟',
                    style: AppText.meta(t, size: 13)),
                const SizedBox(height: AppSpace.sm),
                Wrap(
                  spacing: AppSpace.sm,
                  runSpacing: AppSpace.sm,
                  children: <Widget>[
                    for (final LiftLoad l in LiftLoad.values)
                      _Chip(
                        key: Key('machine-load-${l.name}'),
                        label: l.short,
                        on: _load == l,
                        onTap: () => setState(() => _load = l),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpace.md),
              Row(
                children: <Widget>[
                  _photoPreview(t, _photo),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: AppButton(
                      key: const Key('machine-photo'),
                      label: _photo == null ? 'صوّر الجهاز' : 'غيّر الصورة',
                      tone: AppButtonTone.outline,
                      arrow: false,
                      onPressed: () async {
                        if (widget.pickPhoto == null) {
                          return;
                        }
                        final String? path = await widget.pickPhoto!();
                        if (path != null && path.isNotEmpty && mounted) {
                          setState(() => _photo = path);
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.lg),
              if (!_ready || _triedToSave)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    'اكتب اسم الجهاز واختار عضلة واحدة على الأقل عشان تحفظ.',
                    key: const Key('machine-save-why'),
                    style: AppText.caption(t, size: 13),
                  ),
                ),
              AppButton(
                key: const Key('machine-save'),
                label: 'احفظ',
                arrow: false,
                // Always tappable, and it always answers. A disabled button
                // that looks enabled is a button a member presses for a minute
                // and gets nothing from: if he has not finished the form, the
                // tap says which part is missing; if he has, it saves.
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _photoPreview(AppTokens t, String? path) {
  if (path != null && path.isNotEmpty) {
    final File file = File(path);
    if (file.existsSync()) {
      return ClipRRect(
        borderRadius: AppRadius.smAll,
        child: Image.file(file,
            key: const Key('machine-photo-preview'),
            width: 48,
            height: 48,
            fit: BoxFit.cover),
      );
    }
  }
  return ExerciseThumb(
    path: null,
    size: 48,
    keyPrefix: 'machine-photo-empty',
  );
}

class _Chip extends StatelessWidget {
  const _Chip(
      {super.key,
      required this.label,
      required this.on,
      required this.onTap});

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
