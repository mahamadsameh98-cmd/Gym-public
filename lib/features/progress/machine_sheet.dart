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
  final TextEditingController typed = TextEditingController(text: name);
  final Set<ExerciseGroup> chosen = <ExerciseGroup>{...groups};
  LiftLoad convention = load;
  String? photo = photoPath;

  return showModalBottomSheet<MachineDraft>(
    context: context,
    isScrollControlled: true,
    backgroundColor: t.surface,
    builder: (BuildContext sheet) => StatefulBuilder(
      builder: (BuildContext context, StateSetter setSheet) {
        final bool ready = typed.text.trim().isNotEmpty && chosen.isNotEmpty;
        return Padding(
          padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(title, style: AppText.label(t, size: 15)),
                  const SizedBox(height: AppSpace.sm),
                  TextField(
                    key: const Key('machine-name'),
                    controller: typed,
                    style: AppText.body(t, size: 14),
                    textDirection: TextDirection.rtl,
                    decoration: const InputDecoration(
                      hintText: 'اسم الجهاز، بالعربي أو الإنجليزي',
                    ),
                    onChanged: (_) => setSheet(() {}),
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
                          on: chosen.contains(g),
                          onTap: () => setSheet(() {
                            if (chosen.contains(g)) {
                              chosen.remove(g);
                            } else {
                              chosen.add(g);
                            }
                          }),
                        ),
                    ],
                  ),
                  if (showLoad) ...<Widget>[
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
                            on: convention == l,
                            onTap: () => setSheet(() => convention = l),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: AppSpace.md),
                  Row(
                    children: <Widget>[
                      _photoPreview(t, photo),
                      const SizedBox(width: AppSpace.md),
                      Expanded(
                        child: AppButton(
                          key: const Key('machine-photo'),
                          label: photo == null ? 'صوّر الجهاز' : 'غيّر الصورة',
                          tone: AppButtonTone.outline,
                          arrow: false,
                          onPressed: () async {
                            if (pickPhoto == null) {
                              return;
                            }
                            final String? path = await pickPhoto();
                            if (path != null && path.isNotEmpty) {
                              setSheet(() => photo = path);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.lg),
                  if (!ready)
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
                    onPressed: ready
                        ? () => Navigator.of(sheet).pop(MachineDraft(
                              name: typed.text.trim(),
                              groups: chosen.toList(growable: false),
                              load: convention,
                              photoPath: photo,
                              exerciseId: exerciseId,
                            ))
                        : null,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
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
