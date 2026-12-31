import 'package:flutter/material.dart';

import '../../data/training/rest_timer.dart';
import '../../data/training/water_tracker.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/screen_header.dart';
import 'water_card.dart';

/// Today's water, on its own screen.
///
/// It used to be a card sitting open on «تقدّمي»: a label, two buttons, a
/// settings toggle and five fields on the tab. He asked for one row that opens
/// the tracker, the same as the rest timer, so the tab stays a list of what he
/// did and the water is somewhere he goes on purpose.
class WaterScreen extends StatelessWidget {
  const WaterScreen({
    super.key,
    required this.memberId,
    this.tracker,
    this.alarm,
  });

  final String memberId;

  /// Injectable for tests: a tracker with a fake clock.
  final WaterTracker? tracker;
  final RestAlarm? alarm;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            const ScreenHeader(
              title: 'المية',
              subtitle: 'اشرب على مهلك، والهدف 3 لتر في اليوم',
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg, 0, AppSpace.lg, AppSpace.xl),
                child: WaterCard(
                  memberId: memberId,
                  tracker: tracker,
                  alarm: alarm,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The one row on «تقدّمي» that opens the water screen.
class WaterButton extends StatelessWidget {
  const WaterButton({super.key, required this.memberId});

  final String memberId;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Semantics(
      button: true,
      child: InkWell(
        key: const Key('water-button'),
        borderRadius: AppRadius.smAll,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (BuildContext _) => WaterScreen(memberId: memberId),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: <Widget>[
              Text('المية', style: AppText.label(t, size: 15)),
              const SizedBox(width: AppSpace.sm),
              Icon(Icons.chevron_left, size: 20, color: t.textMuted),
              const Spacer(),
              Text(
                '3 لتر في اليوم',
                style: AppText.caption(t, size: 12).copyWith(color: t.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
