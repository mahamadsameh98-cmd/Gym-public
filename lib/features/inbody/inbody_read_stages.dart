import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../widgets/surface_card.dart';

/// Where the read has got to, named after what the phone is actually doing.
///
/// One spinner over «بنقرا الصورة» covered three separate steps: running the
/// reader, deciding which number belongs to which field, and keeping what was
/// read so a wrong number can be traced back to the sheet. The member sees the
/// step he is waiting on instead of a word that covers all of them.
///
/// None of these steps confirms a number and none of them saves a reading. The
/// reader's text is what is kept; the member's reading is written only after he
/// has seen the numbers on the confirmation screen and agreed to them.
enum InBodyReadStage {
  /// Nothing running.
  idle,

  /// The on-device reader is looking at the photo.
  reading,

  /// The first pass came back with only some of the sheet, so the prepared
  /// copy of the same photo is being read.
  secondPass,

  /// The words it found are being matched to the fields of the sheet.
  placing,

  /// The sheet's own text is being kept, so a wrong number can be traced to
  /// the sheet it came from. The reading itself is not written here.
  saving;

  /// The steps that run, in order, with what each one is doing.
  static const List<InBodyReadStage> steps = <InBodyReadStage>[
    InBodyReadStage.reading,
    InBodyReadStage.placing,
    InBodyReadStage.saving,
  ];

  /// The steps as they will actually run: the second pass only exists when the
  /// first one came back incomplete.
  static List<InBodyReadStage> stepsFor({bool secondPass = false}) =>
      <InBodyReadStage>[
        InBodyReadStage.reading,
        if (secondPass) InBodyReadStage.secondPass,
        InBodyReadStage.placing,
        InBodyReadStage.saving,
      ];

  String get label {
    switch (this) {
      case InBodyReadStage.idle:
        return '';
      case InBodyReadStage.reading:
        return 'بنقرا الكلام اللي على الورقة';
      case InBodyReadStage.secondPass:
        return 'بنقرا نسخة أوضح من نفس الورقة';
      case InBodyReadStage.placing:
        return 'بنحط كل رقم في خانته';
      case InBodyReadStage.saving:
        // The sheet's own text, kept so a wrong number can be traced back to
        // it. Not the member's reading: that is written after he confirms it.
        return 'بنحفظ نص الورقة للمراجعة';
    }
  }
}

/// The three steps, the one running marked and the ones behind it ticked.
///
/// No percentage and no countdown: the reader runs for as long as the sheet
/// takes, and a bar that guesses would be a promise the phone cannot keep.
class InBodyReadStages extends StatelessWidget {
  const InBodyReadStages({
    super.key,
    required this.stage,
    this.secondPass = false,
  });

  final InBodyReadStage stage;

  /// Whether the prepared copy is being read after the first pass came back
  /// short. The row only appears when it really runs.
  final bool secondPass;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    if (stage == InBodyReadStage.idle) {
      return const SizedBox.shrink();
    }
    final List<InBodyReadStage> steps = InBodyReadStage.stepsFor(
      secondPass: secondPass || stage == InBodyReadStage.secondPass,
    );
    final int current = steps.indexOf(stage);
    return SurfaceCard(
      key: const Key('inbody-read-stages'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (int i = 0; i < steps.length; i++)
            Padding(
              padding: EdgeInsets.only(
                bottom: i == steps.length - 1 ? 0 : 10,
              ),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: i < current
                        ? GymIcon(GymIcons.check, size: 16, color: t.action)
                        : (i == current
                            ? CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  t.action,
                                ),
                              )
                            : const SizedBox.shrink()),
                  ),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: Text(
                      steps[i].label,
                      style: i == current
                          ? AppText.body(t, size: 13)
                          : AppText.caption(t, size: 12).copyWith(
                              color: i < current ? t.textMuted : t.textMuted,
                            ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
