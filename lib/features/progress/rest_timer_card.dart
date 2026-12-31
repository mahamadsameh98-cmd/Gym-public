import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/notifications/rest_alarm.dart';
import '../../data/training/rest_timer.dart';
import '../../models/lift_log.dart' show latinDigits;
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/surface_card.dart';

/// The rest between sets, on «تقدّمي».
///
/// The countdown is read from the clock, not counted by the screen, and the
/// ring is the phone's own alarm: a member who puts the phone down between sets
/// comes back to the right number, and the phone rings even with the screen
/// locked. Without the notification permission the timer still runs and still
/// shows the time; the card says in one line that it will not ring.
class RestTimerCard extends StatefulWidget {
  const RestTimerCard({
    super.key,
    required this.memberId,
    this.controller,
  });

  final String memberId;

  /// Injectable for tests: a controller with a fake clock and a silent alarm.
  final RestTimerController? controller;

  @override
  State<RestTimerCard> createState() => _RestTimerCardState();
}

class _RestTimerCardState extends State<RestTimerCard> {
  late final LocalRestAlarm _alarm = LocalRestAlarm();
  late final RestTimerController _timer = widget.controller ??
      RestTimerController(
        memberId: widget.memberId,
        store: RestTimerStore(),
        alarm: _alarm,
      );

  final TextEditingController _minutes = TextEditingController();
  final TextEditingController _seconds = TextEditingController();
  String? _refused;

  @override
  void initState() {
    super.initState();
    _timer.addListener(_changed);
    unawaited(_timer.restore());
  }

  void _changed() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _timer.removeListener(_changed);
    _minutes.dispose();
    _seconds.dispose();
    if (widget.controller == null) {
      _timer.dispose();
    }
    super.dispose();
  }

  Future<void> _start(Duration duration) async {
    final bool ok = await _timer.start(duration);
    if (!ok && mounted) {
      setState(() => _refused =
          'المدة لازم تكون بين ثانية و60 دقيقة.');
    } else if (mounted) {
      setState(() => _refused = null);
    }
  }

  Future<void> _startTyped() async {
    final int minutes = int.tryParse(latinDigits(_minutes.text).trim()) ?? 0;
    final int seconds = int.tryParse(latinDigits(_seconds.text).trim()) ?? 0;
    await _start(Duration(minutes: minutes, seconds: seconds));
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final bool running = _timer.isRunning;
    return SurfaceCard(
      key: const Key('rest-timer-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text('مؤقت الراحة', style: AppText.label(t, size: 15)),
              const Spacer(),
              Text(
                running ? 'شغّال' : 'جاهز',
                style: AppText.caption(t, size: 12).copyWith(
                  color: running ? t.action : t.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            restClock(_timer.remaining),
            key: const Key('rest-timer-clock'),
            style: AppText.h1(t, size: 40),
          ),
          const SizedBox(height: AppSpace.sm),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final Duration d in RestTimerController.quick)
                AppButton(
                  key: Key('rest-quick-${d.inSeconds}'),
                  label: d.inMinutes >= 1
                      ? '${d.inMinutes} د'
                      : '${d.inSeconds} ث',
                  tone: AppButtonTone.outline,
                  expand: false,
                  height: 40,
                  onPressed: () => _start(d),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: const Key('rest-minutes'),
                  controller: _minutes,
                  keyboardType: TextInputType.number,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(labelText: 'دقايق'),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: TextField(
                  key: const Key('rest-seconds'),
                  controller: _seconds,
                  keyboardType: TextInputType.number,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(labelText: 'ثواني'),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              AppButton(
                key: const Key('rest-start-typed'),
                label: 'ابدأ',
                expand: false,
                onPressed: _startTyped,
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Row(
            children: <Widget>[
              Expanded(
                child: AppButton(
                  key: const Key('rest-stop'),
                  label: 'إيقاف',
                  tone: AppButtonTone.outline,
                  onPressed: running ? _timer.stop : null,
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: AppButton(
                  key: const Key('rest-reset'),
                  label: 'تصفير',
                  tone: AppButtonTone.ghost,
                  onPressed: _timer.reset,
                ),
              ),
            ],
          ),
          if (_refused != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(_refused!,
                  style: AppText.caption(t, size: 12).copyWith(color: t.danger)),
            ),
          if (running && !_alarm.canRing)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'الإشعار مش مسموح على الجهاز، فالمؤقت هيرن على الشاشة بس.',
                key: const Key('rest-timer-no-permission'),
                style: AppText.caption(t, size: 12).copyWith(color: t.textMuted),
              ),
            ),
        ],
      ),
    );
  }
}
