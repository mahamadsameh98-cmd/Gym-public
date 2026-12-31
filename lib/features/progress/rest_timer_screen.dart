import 'package:flutter/material.dart';

import '../../data/training/rest_timer.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/screen_header.dart';
import 'rest_timer_card.dart';

/// The rest between sets, on its own screen.
///
/// It used to be a card on «تقدّمي»: a clock, six quick buttons, two fields and
/// three more buttons sitting open on the tab a member uses between exercises.
/// He asked for one row that opens the timer, so the tab stays a list of what he
/// did and the timer is somewhere he goes on purpose.
class RestTimerScreen extends StatelessWidget {
  const RestTimerScreen({super.key, required this.memberId, this.controller});

  final String memberId;

  /// Injectable for tests: a controller with a fake clock and a silent alarm.
  final RestTimerController? controller;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            const ScreenHeader(
              title: 'مؤقت الراحة',
              subtitle: 'بين المجموعات، بالوقت اللي تحبه',
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg, 0, AppSpace.lg, AppSpace.xl),
                child: RestTimerCard(
                  memberId: memberId,
                  controller: controller,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One row on «تقدّمي»: the timer's name, what it is doing, and a door.
class RestTimerButton extends StatelessWidget {
  const RestTimerButton({super.key, required this.memberId});

  final String memberId;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Semantics(
      button: true,
      child: InkWell(
        key: const Key('rest-timer-button'),
        borderRadius: AppRadius.smAll,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (BuildContext _) => RestTimerScreen(memberId: memberId),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: <Widget>[
              Text('مؤقت الراحة', style: AppText.label(t, size: 15)),
              const SizedBox(width: AppSpace.sm),
              Icon(Icons.chevron_left, size: 20, color: t.textMuted),
              const Spacer(),
              Text(
                'بين المجموعات',
                style: AppText.caption(t, size: 12).copyWith(color: t.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
