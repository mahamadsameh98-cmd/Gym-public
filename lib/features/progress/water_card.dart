import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/notifications/rest_alarm.dart';
import '../../data/training/rest_timer.dart' show RestAlarm;
import '../../data/training/water_tracker.dart';
import '../../models/lift_log.dart' show latinDigits;
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/progress.dart';
import '../../widgets/surface_card.dart';

/// The water, next to the rest timer on «تقدّمي».
///
/// One button that adds the serving he chose and says where he is: «1.25 من 2
/// لتر». The reminders come from the hours he set and what he has already
/// drunk, and he gets one nudge a day when he falls behind, not a stream of
/// them. Without the notification permission the count still works; the card
/// says the nudge will not arrive.
class WaterCard extends StatefulWidget {
  const WaterCard({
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
  State<WaterCard> createState() => _WaterCardState();
}

class _WaterCardState extends State<WaterCard> {
  late final RestAlarm _alarm = widget.alarm ??
      LocalRestAlarm(
        channelId: 'gymreach_water',
        channelName: 'متابعة المياه',
        channelDescription: 'تنبيه واحد لما تكون متأخر عن شرب المياه.',
        notificationId: 4501,
      );
  late final WaterTracker _water = widget.tracker ??
      WaterTracker(memberId: widget.memberId, store: WaterStore());

  final TextEditingController _target = TextEditingController();
  final TextEditingController _serving = TextEditingController();
  final TextEditingController _from = TextEditingController();
  final TextEditingController _to = TextEditingController();
  bool _showSettings = false;
  String? _refused;

  @override
  void initState() {
    super.initState();
    _water.addListener(_changed);
    unawaited(_load());
  }

  Future<void> _load() async {
    await _water.load();
    _fillSettings();
    await _scheduleNudge();
  }

  void _fillSettings() {
    final WaterSettings s = _water.settings;
    _target.text = (s.targetMl / 1000).toString();
    _serving.text = '${s.servingMl}';
    _from.text = _clock(s.windowStartMinute);
    _to.text = _clock(s.windowEndMinute);
    _times = <int>[...?s.manualReminders];
  }

  static String _clock(int minute) =>
      '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';

  static int? _minute(String raw) {
    final List<String> parts = latinDigits(raw).trim().split(':');
    if (parts.length != 2) {
      return null;
    }
    final int? h = int.tryParse(parts[0].trim());
    final int? m = int.tryParse(parts[1].trim());
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return null;
    }
    return h * 60 + m;
  }

  void _changed() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _water.removeListener(_changed);
    _target.dispose();
    _serving.dispose();
    _from.dispose();
    _to.dispose();
    if (widget.tracker == null) {
      _water.dispose();
    }
    super.dispose();
  }

  /// One reminder at the next moment it makes sense, or the single nudge when
  /// he is behind. A scheduled reminder is the phone's, so it arrives with the
  /// app closed.
  Future<void> _scheduleNudge() async {
    final DateTime? next = _water.nextReminder();
    if (next == null) {
      return;
    }
    await _alarm.schedule(
      next,
      title: 'وقت المياه',
      body: _water.isLate
          ? 'متأخر عن هدفك شوية. ${_water.label}'
          : 'فاضل ${_water.label} النهارده.',
    );
  }

  /// The reminder times he set himself, in minutes from midnight.
  List<int> _times = <int>[];

  Future<void> _addTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 10, minute: 0),
    );
    if (picked == null || !mounted) {
      return;
    }
    final int minute = picked.hour * 60 + picked.minute;
    setState(() {
      if (!_times.contains(minute)) {
        _times = <int>[..._times, minute]..sort();
      }
    });
  }

  Future<void> _add() async {
    final bool ok = await _water.add();
    if (!mounted) {
      return;
    }
    if (!ok) {
      setState(() => _refused = 'الإعدادات مش مظبوطة، ظبطها الأول.');
      return;
    }
    setState(() => _refused = null);
    await _scheduleNudge();
  }

  Future<void> _save() async {
    final int targetMl =
        ((double.tryParse(latinDigits(_target.text).trim()) ?? 0) * 1000).round();
    final int? serving = int.tryParse(latinDigits(_serving.text).trim());
    final int? from = _minute(_from.text);
    final int? to = _minute(_to.text);
    if (serving == null || from == null || to == null || targetMl <= 0) {
      setState(() => _refused = 'اكتب الأرقام صح: الهدف باللتر، والحصة بالمل، والوقت 8:00.');
      return;
    }
    final bool ok = await _water.saveSettings(WaterSettings(
      targetMl: targetMl,
      servingMl: serving,
      windowStartMinute: from,
      windowEndMinute: to,
      // His own times when he set any; the computed spread otherwise.
      manualReminders: _times.isEmpty ? null : List<int>.of(_times),
    ));
    if (!mounted) {
      return;
    }
    setState(() {
      if (ok) {
        _times = <int>[...?_water.settings.manualReminders];
      }
      _refused = ok
          ? null
          : 'الهدف لازم يكون من 0.5 لـ6 لتر، والحصة من 100 لـ1000 مل، والنهاية بعد البداية.';
      if (ok) {
        _showSettings = false;
      }
    });
    if (ok) {
      await _scheduleNudge();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final double progress =
        _water.targetMl == 0 ? 0 : (_water.totalMl / _water.targetMl).clamp(0, 1);
    return SurfaceCard(
      key: const Key('water-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text('متابعة المياه', style: AppText.label(t, size: 15)),
              const Spacer(),
              TextButton(
                key: const Key('water-settings-toggle'),
                onPressed: () => setState(() => _showSettings = !_showSettings),
                child: Text(_showSettings ? 'إغلاق' : 'إعدادات',
                    style: AppText.caption(t, size: 12)),
              ),
            ],
          ),
          Text(_water.label,
              key: const Key('water-label'), style: AppText.h1(t, size: 26)),
          const SizedBox(height: 6),
          ProgressBar(value: progress, height: 8),
          const SizedBox(height: AppSpace.md),
          Row(
            children: <Widget>[
              Expanded(
                child: AppButton(
                  key: const Key('water-add'),
                  label: '+${_water.settings.servingMl} مل',
                  onPressed: _add,
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              AppButton(
                key: const Key('water-undo'),
                label: 'تراجع',
                tone: AppButtonTone.ghost,
                expand: false,
                onPressed: _water.undo,
              ),
            ],
          ),
          if (_refused != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(_refused!,
                  style: AppText.caption(t, size: 12).copyWith(color: t.danger)),
            ),
          if (_showSettings) ...<Widget>[
            const SizedBox(height: AppSpace.md),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    key: const Key('water-target'),
                    controller: _target,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(labelText: 'الهدف (لتر)'),
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: TextField(
                    key: const Key('water-serving'),
                    controller: _serving,
                    keyboardType: TextInputType.number,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(labelText: 'الحصة (مل)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    key: const Key('water-from'),
                    controller: _from,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(labelText: 'من'),
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: TextField(
                    key: const Key('water-to'),
                    controller: _to,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(labelText: 'لـ'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            Text('مواعيد التنبيه', style: AppText.meta(t, size: 13)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final int m in _times)
                  InputChip(
                    key: Key('water-time-$m'),
                    label: Text(_clock(m)),
                    onDeleted: () => setState(() {
                      _times = <int>[..._times]..remove(m);
                    }),
                  ),
                ActionChip(
                  key: const Key('water-time-add'),
                  avatar: Icon(Icons.add, size: 16, color: t.text),
                  label: Text('أضف وقت',
                      style: AppText.meta(t, size: 12)
                          .copyWith(color: t.text)),
                  onPressed: _addTime,
                ),
              ],
            ),
            if (_times.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'من غير مواعيد، التطبيق يوزّع التنبيهات على اليوم بنفسه.',
                  key: const Key('water-times-computed'),
                  style: AppText.caption(t, size: 12)
                      .copyWith(color: t.textMuted),
                ),
              ),
            const SizedBox(height: AppSpace.sm),
            AppButton(
              key: const Key('water-save'),
              label: 'حفظ',
              tone: AppButtonTone.outline,
              onPressed: _save,
            ),
          ],
        ],
      ),
    );
  }
}
