import 'package:flutter/material.dart';

import '../../models/provider_dashboard.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../widgets/avatar.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

/// One subscribed member's file, as the provider opens it: the intake, this
/// week's plan and this week's measurements. The three screens behind these
/// rows come next; this is the frame they hang in, and the order they unlock
/// in is the same for every member.
class MemberFollowUpScreen extends StatelessWidget {
  const MemberFollowUpScreen({super.key, required this.member});

  final FollowUpMember member;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            ScreenHeader(
              title: member.name,
              subtitle: '${member.subscription} · ${member.since}',
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: SurfaceCard(
                child: Row(
                  children: <Widget>[
                    MemberAvatar(name: member.name, size: 46),
                    const SizedBox(width: AppSpace.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('اشتراك نشط', style: AppText.label(t, size: 14)),
                          const SizedBox(height: 2),
                          Text(
                            member.week ?? member.subscription,
                            style: AppText.meta(t, size: 13),
                          ),
                        ],
                      ),
                    ),
                    const Tag(label: 'مشترك', tone: TagTone.action),
                  ],
                ),
              ),
            ),
            const SectionHeader(title: 'ملف المتابعة'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: Column(
                children: <Widget>[
                  for (final _Part p in _parts())
                    SurfaceCard(
                      margin: const EdgeInsets.only(bottom: AppSpace.md),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          GymIcon(
                            p.icon,
                            size: 18,
                            color: p.state == _PartState.waitingProvider
                                ? t.accent
                                : t.textMuted,
                          ),
                          const SizedBox(width: AppSpace.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                // The tag keeps its whole word: when the title
                                // is long at 360dp it drops to the next line
                                // instead of pushing past the card.
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: <Widget>[
                                    Text(p.title,
                                        style: AppText.label(t, size: 13.5)),
                                    Tag(
                                      label: p.state.label,
                                      tone: p.state.tone,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(p.detail,
                                    style: AppText.meta(t, size: 13)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.lg,
                AppSpace.sm,
                AppSpace.lg,
                AppSpace.xxl,
              ),
              child: Text(
                'الاستمارة والخطة والقياسات بتتفتح من هنا. العضو بيقرا الخطة بس، والكتابة والتعديل على إيدك.',
                style: AppText.meta(t, size: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<_Part> _parts() {
    final FollowUpStage s = member.stage;
    final bool intakeDone =
        s != FollowUpStage.intakeClosed && s != FollowUpStage.intakeOpen;
    return <_Part>[
      _Part(
        title: 'الاستمارة',
        icon: GymIcons.info,
        detail: 'بتتعبا مرة واحدة، وبتفضل مع العضو طول المتابعة.',
        state: s == FollowUpStage.intakeClosed
            ? _PartState.waitingProvider
            : (s == FollowUpStage.intakeOpen
                ? _PartState.waitingMember
                : _PartState.done),
      ),
      _Part(
        title: 'خطة الأسبوع',
        icon: GymIcons.nutrition,
        detail: 'إنت بتكتبها وتعدّلها، والعضو بيشوفها للقراءة بس.',
        state: !intakeDone
            ? _PartState.closed
            : (s == FollowUpStage.planDue
                ? _PartState.waitingProvider
                : _PartState.done),
      ),
      _Part(
        title: 'القياسات',
        icon: GymIcons.chart,
        detail: 'قراءة كل أسبوع، والاتجاه بيتحسب لوحده.',
        // Measurements open once the week's plan is out: there is nothing to
        // measure against before that.
        state:
            (s == FollowUpStage.planSent || s == FollowUpStage.measurementsDue)
                ? _PartState.waitingMember
                : _PartState.closed,
      ),
    ];
  }
}

enum _PartState { closed, waitingMember, waitingProvider, done }

extension _PartStateInfo on _PartState {
  String get label {
    switch (this) {
      case _PartState.closed:
        return 'مقفولة';
      case _PartState.waitingMember:
        return 'مستنية العضو';
      case _PartState.waitingProvider:
        return 'مستنية منك';
      case _PartState.done:
        return 'خلصت';
    }
  }

  TagTone get tone {
    switch (this) {
      case _PartState.closed:
        return TagTone.neutral;
      case _PartState.waitingMember:
        return TagTone.neutral;
      case _PartState.waitingProvider:
        return TagTone.action;
      case _PartState.done:
        return TagTone.action;
    }
  }
}

class _Part {
  const _Part({
    required this.title,
    required this.icon,
    required this.detail,
    required this.state,
  });

  final String title;
  final GymIconData icon;
  final String detail;
  final _PartState state;
}
