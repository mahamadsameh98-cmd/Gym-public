import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/measurements.dart';
import '../../theme/app_theme.dart';
import '../../util/format.dart';
import '../../theme/tokens.dart';
import '../../widgets/demo_note.dart';
import '../../widgets/awaiting_panel.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';
import 'plan_edit_screen.dart';

/// The nutritionist's own list: who sent this week's numbers, who did not, and
/// one tap to remind the ones who did not.
class MemberSheetsScreen extends StatefulWidget {
  const MemberSheetsScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<MemberSheetsScreen> createState() => _MemberSheetsScreenState();
}

class _MemberSheetsScreenState extends State<MemberSheetsScreen> {
  late Future<List<MemberSheet>> _sheets = widget.api.memberSheets();

  Future<void> _remind(MemberSheet m) async {
    await widget.api.remindMeasurements(m.id);
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<MemberSheet>>(
          future: _sheets,
          builder:
              (BuildContext context, AsyncSnapshot<List<MemberSheet>> snap) {
            final List<MemberSheet>? all = snap.data;
            if (all == null) {
              return AwaitingPanel(
                error: snap.hasError ? loadSentence(snap.error!) : null,
                onRetry: () => setState(() {
                  _sheets = widget.api.memberSheets();
                }),
              );
            }
            final List<MemberSheet> missing =
                all.where((MemberSheet m) => !m.submittedThisWeek).toList();
            final List<MemberSheet> done =
                all.where((MemberSheet m) => m.submittedThisWeek).toList();
            return ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                const DemoNote(),
                ScreenHeader(
                  title: 'قياسات الأعضاء',
                  subtitle: 'الأسبوع 3 من 4',
                ),
                SectionHeader(
                    title: 'لسه ما سجلوش',
                    meta: countLabel(missing.length, 'أعضاء', 'عضو', 'أعضاء')),
                if (missing.isEmpty)
                  _empty(t, 'كل الأعضاء سجلوا قياسات الأسبوع. مفيش حد ناقص.')
                else
                  for (final MemberSheet m in missing)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.lg,
                        0,
                        AppSpace.lg,
                        AppSpace.md,
                      ),
                      child: _card(t, m),
                    ),
                SectionHeader(
                    title: 'سجلوا',
                    meta: countLabel(done.length, 'أعضاء', 'عضو', 'أعضاء')),
                if (done.isEmpty)
                  _empty(t, 'مفيش حد سجل لسه.')
                else
                  for (final MemberSheet m in done)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.lg,
                        0,
                        AppSpace.lg,
                        AppSpace.md,
                      ),
                      child: _card(t, m),
                    ),
                const SizedBox(height: AppSpace.xxl),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _empty(AppTokens t, String line) => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.lg,
          0,
          AppSpace.lg,
          AppSpace.lg,
        ),
        child: Text(line, style: AppText.meta(t, size: 13)),
      );

  Widget _card(AppTokens t, MemberSheet m) {
    final MeasurementWeek? last = m.last;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(m.name, style: AppText.label(t, size: 14)),
              const Spacer(),
              Tag(
                label: m.submittedThisWeek ? 'سجل' : 'ناقص',
                tone: m.submittedThisWeek ? TagTone.neutral : TagTone.action,
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(m.planLabel, style: AppText.meta(t, size: 13)),
          if (last != null) ...<Widget>[
            const SizedBox(height: AppSpace.sm),
            Text(
              'آخر قياس ${last.date} · '
              '${last.of(MeasurePoint.weight)?.toStringAsFixed(1) ?? '—'} كجم · '
              'وسط ${last.of(MeasurePoint.waist)?.round() ?? '—'} سم',
              style: AppText.caption(t, size: 13),
            ),
          ],
          if (!m.submittedThisWeek) ...<Widget>[
            const SizedBox(height: AppSpace.md),
            if (m.reminded)
              Text('اتبعتله تذكير النهاردة', style: AppText.meta(t, size: 13))
            else
              AppButton(
                label: 'فكّره يبعت قياسات الأسبوع',
                tone: AppButtonTone.outline,
                arrow: false,
                onPressed: () => _remind(m),
              ),
          ],
          const SizedBox(height: AppSpace.md),
          AppButton(
            label: 'خطة الأسبوع',
            tone: AppButtonTone.outline,
            arrow: false,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (BuildContext context) => PlanEditScreen(
                  api: widget.api,
                  memberId: m.id,
                  memberName: m.name,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
