import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/inbody.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import 'compare_reports_screen.dart';
import '../../data/inbody/ai_reader.dart';
import 'inbody_capture_screen.dart';

/// The member's own weigh-ins, newest first.
///
/// Every row here came from a confirmation screen: this list is the record he
/// agreed to, and nothing else writes to it. Each row shows the change against
/// the reading before it, because a number on its own says little and the
/// difference is what he came to see.
class InBodyHistoryScreen extends StatefulWidget {
  const InBodyHistoryScreen({
    super.key,
    required this.api,
    required this.memberId,
  });

  final ApiClient api;
  final String memberId;

  @override
  State<InBodyHistoryScreen> createState() => _InBodyHistoryScreenState();
}

class _InBodyHistoryScreenState extends State<InBodyHistoryScreen> {
  late Future<List<InBodyReading>> _rows =
      widget.api.inBodyReadings(widget.memberId);

  void _reload() {
    setState(() {
      _rows = widget.api.inBodyReadings(widget.memberId);
    });
  }

  Future<void> _add() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => InBodyCaptureScreen(
            aiReader: GeminiInBodyReader(),
          api: widget.api,
          memberId: widget.memberId,
        ),
      ),
    );
    if (mounted) {
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<InBodyReading>>(
          future: _rows,
          builder: (BuildContext context,
              AsyncSnapshot<List<InBodyReading>> snap) {
            final List<InBodyReading> rows = snap.data ?? const <InBodyReading>[];
            // Newest first, so the change under each row compares with the one
            // he did before it.
            final List<InBodyReading> newest = rows.reversed.toList();
            return ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.lg,
                0,
                AppSpace.lg,
                AppSpace.lg,
              ),
              children: <Widget>[
                const ScreenHeader(
                  title: 'قراءات إن بودي',
                  subtitle: 'كل قراءة شوفتها وحفظتها بنفسك',
                  premium: true,
                ),
                const SizedBox(height: AppSpace.md),
                if (newest.isEmpty)
                  _Empty(tokens: t, onAdd: _add)
                else ...<Widget>[
                  for (int i = 0; i < newest.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpace.sm),
                      child: _ReadingCard(
                        reading: newest[i],
                        previous:
                            i + 1 < newest.length ? newest[i + 1] : null,
                        latest: i == 0,
                      ),
                    ),
                  const SizedBox(height: AppSpace.sm),
                  // Two reports are a comparison, and the comparison is the
                  // reason to keep more than one: it is offered here, where
                  // the readings are, rather than from a menu somewhere else.
                  if (newest.length >= 2) ...<Widget>[
                    AppButton(
                      key: const Key('inbody-history-compare'),
                      label: 'قارن قرايتين',
                      tone: AppButtonTone.outline,
                      arrow: false,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (BuildContext context) => CompareReportsScreen(
                            api: widget.api,
                            memberId: widget.memberId,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpace.sm),
                  ],
                  AppButton(
                    key: const Key('inbody-history-add'),
                    label: 'اقرا تقرير جديد',
                    tone: AppButtonTone.outline,
                    onPressed: _add,
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.tokens, required this.onAdd});

  final AppTokens tokens;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = tokens;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'لسه مفيش قراءة محفوظة.',
            key: const Key('inbody-history-empty'),
            style: AppText.title(t, size: 14),
          ),
          const SizedBox(height: 6),
          Text(
            'صوّر تقرير إن بودي من الجيم، راجع الأرقام، وبعدها هتلاقيها هنا '
            'ومعاها التغيير في كل مرة.',
            style: AppText.meta(t, size: 13),
          ),
          const SizedBox(height: AppSpace.md),
          AppButton(
            key: const Key('inbody-history-first'),
            label: 'اقرا أول تقرير',
            onPressed: onAdd,
          ),
        ],
      ),
    );
  }
}

/// One weigh-in, and what changed since the one before it.
class _ReadingCard extends StatelessWidget {
  const _ReadingCard({
    required this.reading,
    required this.previous,
    required this.latest,
  });

  final InBodyReading reading;
  final InBodyReading? previous;
  final bool latest;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  fullDate(reading.at),
                  style: AppText.label(t, size: 13),
                ),
              ),
              if (latest)
                Text(
                  'آخر قراءة',
                  style: AppText.caption(t, size: 13)
                      .copyWith(color: t.accent),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: _Figure(
                  label: InBodyField.weight.label,
                  value: reading.of(InBodyField.weight),
                  unit: InBodyField.weight.unit,
                  delta: _delta(InBodyField.weight, 1),
                  tokens: t,
                ),
              ),
              Expanded(
                child: _Figure(
                  label: InBodyField.bodyFatPercent.label,
                  value: reading.of(InBodyField.bodyFatPercent),
                  unit: InBodyField.bodyFatPercent.unit,
                  delta: _delta(InBodyField.bodyFatPercent, 1),
                  tokens: t,
                ),
              ),
              Expanded(
                child: _Figure(
                  label: InBodyField.skeletalMuscle.label,
                  value: reading.of(InBodyField.skeletalMuscle),
                  unit: InBodyField.skeletalMuscle.unit,
                  delta: _delta(InBodyField.skeletalMuscle, 1),
                  tokens: t,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// The change since the reading before, or null when there is nothing to
  /// compare with. Shown with its sign, so a drop and a rise cannot be read as
  /// the same number.
  double? _delta(InBodyField field, int decimals) {
    final InBodyReading? before = previous;
    if (before == null) {
      return null;
    }
    final double? now = reading.of(field);
    final double? then = before.of(field);
    if (now == null || then == null) {
      return null;
    }
    return double.parse((now - then).toStringAsFixed(decimals));
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.label,
    required this.value,
    required this.unit,
    required this.delta,
    required this.tokens,
  });

  final String label;
  final double? value;
  final String unit;
  final double? delta;
  final AppTokens tokens;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: AppText.caption(t, size: 13)),
        const SizedBox(height: 2),
        Row(
          children: <Widget>[
            Text(
              value == null ? '—' : _plain(value!),
              style: AppText.label(t, size: 15),
            ),
            if (unit.isNotEmpty) ...<Widget>[
              const SizedBox(width: 3),
              Text(unit, style: AppText.caption(t, size: 13)),
            ],
          ],
        ),
        if (delta != null && delta != 0)
          Text(
            ltr('${delta! > 0 ? '+' : '−'}${_plain(delta!.abs())}'),
            style: AppText.caption(t, size: 13).copyWith(
              color: delta! > 0 ? t.accent : t.success,
            ),
          ),
      ],
    );
  }

  static String _plain(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();
}
