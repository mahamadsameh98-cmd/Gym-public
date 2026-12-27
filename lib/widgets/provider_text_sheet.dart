import 'package:flutter/material.dart';

import '../data/api_client.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'app_button.dart';

/// The provider's own words, edited where he reads them.
///
/// It opens from his profile and writes the same record his page and every
/// member's view of it read, so what he types is what they see. It is offered
/// only to the account the page belongs to.
Future<bool> editProviderText(
  BuildContext context, {
  required ApiClient api,
  required String providerId,
  required String name,
  required String headline,
  required String bio,
  String nameLabel = 'الاسم',
  String headlineLabel = 'السطر اللي تحت الاسم',
  String bioLabel = 'الوصف',
}) async {
  final AppTokens t = TokensScope.of(context);
  final TextEditingController nameController =
      TextEditingController(text: name);
  final TextEditingController headlineController =
      TextEditingController(text: headline);
  final TextEditingController bioController = TextEditingController(text: bio);
  bool busy = false;
  String error = '';

  final bool? saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: t.surface,
    showDragHandle: true,
    builder: (BuildContext sheet) {
      return StatefulBuilder(
        builder: (BuildContext context, StateSetter setSheet) {
          Future<void> save() async {
            setSheet(() {
              busy = true;
              error = '';
            });
            try {
              await api.setProviderText(
                providerId,
                name: nameController.text.trim(),
                headline: headlineController.text.trim(),
                bio: bioController.text.trim(),
              );
              if (sheet.mounted) {
                Navigator.of(sheet).pop(true);
              }
            } on Exception catch (e) {
              setSheet(() {
                error = '$e';
                busy = false;
              });
            }
          }

          return Padding(
            padding: EdgeInsets.only(
              left: AppSpace.lg,
              right: AppSpace.lg,
              top: AppSpace.sm,
              bottom: MediaQuery.of(context).viewInsets.bottom + AppSpace.lg,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('عدّل صفحتك', style: AppText.title(t, size: 16)),
                  const SizedBox(height: 4),
                  Text(
                    'اللي بتكتبه هنا هو اللي بيتحفظ على صفحتك، واللي الأعضاء '
                    'بيشوفوه.',
                    style: AppText.caption(t, size: 13),
                  ),
                  const SizedBox(height: AppSpace.md),
                  _Field(
                    fieldKey: const Key('provider-text-name'),
                    label: nameLabel,
                    controller: nameController,
                    tokens: t,
                  ),
                  const SizedBox(height: AppSpace.sm),
                  _Field(
                    fieldKey: const Key('provider-text-headline'),
                    label: headlineLabel,
                    controller: headlineController,
                    tokens: t,
                  ),
                  const SizedBox(height: AppSpace.sm),
                  _Field(
                    fieldKey: const Key('provider-text-bio'),
                    label: bioLabel,
                    controller: bioController,
                    tokens: t,
                    lines: 4,
                  ),
                  if (error.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      error,
                      key: const Key('provider-text-error'),
                      style: AppText.meta(t, size: 13)
                          .copyWith(color: t.danger),
                    ),
                  ],
                  const SizedBox(height: AppSpace.md),
                  AppButton(
                    key: const Key('provider-text-save'),
                    label: busy ? 'بنحفظ…' : 'احفظ',
                    onPressed: busy ? null : save,
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
  nameController.dispose();
  headlineController.dispose();
  bioController.dispose();
  return saved ?? false;
}

class _Field extends StatelessWidget {
  const _Field({
    required this.fieldKey,
    required this.label,
    required this.controller,
    required this.tokens,
    this.lines = 1,
  });

  final Key fieldKey;
  final String label;
  final TextEditingController controller;
  final AppTokens tokens;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: AppText.caption(t, size: 13)),
        const SizedBox(height: 4),
        TextField(
          key: fieldKey,
          controller: controller,
          minLines: lines,
          maxLines: lines == 1 ? 1 : lines,
          style: AppText.body(t, size: 13),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: t.background,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: t.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: t.borderStrong),
            ),
          ),
        ),
      ],
    );
  }
}
