import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/gym_analytics.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../widgets/demo_note.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/stat_tile.dart';
import '../../widgets/surface_card.dart';

/// What the gym's own records say about it.
///
/// Every figure is a count over booking records: who holds a period now, when
/// the periods started, which branch each was bought at, and who came back.
/// What the records cannot say is left off the page and named at the foot of
/// it, rather than drawn as a zero: a gym reading "0 EGP" believes it sold
/// nothing, when the truth is that nothing records its sales.
class GymAnalyticsScreen extends StatefulWidget {
  const GymAnalyticsScreen({
    super.key,
    required this.api,
    required this.gymId,
  });

  final ApiClient api;
  final String gymId;

  @override
  State<GymAnalyticsScreen> createState() => _GymAnalyticsScreenState();
}

class _GymAnalyticsScreenState extends State<GymAnalyticsScreen> {
  late Future<GymAnalytics> _data = widget.api.gymAnalytics(widget.gymId);

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<GymAnalytics>(
          future: _data,
          builder: (BuildContext context, AsyncSnapshot<GymAnalytics> snap) {
            final GymAnalytics? a = snap.data;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                ScreenHeader(title: 'أرقام الجيم'),
                const DemoNote(
                  what: 'الاشتراكات اللي الأرقام دي متحسبة عليها بيانات '
                      'تجريبية محفوظة في ذاكرة التطبيق، مش سجل حقيقي ولا '
                      'متزامن مع جهاز تاني.',
                ),
                Expanded(
                  child: a == null
                      ? Center(
                          child: snap.hasError
                              ? Text('مقدرناش نقرا الأرقام.',
                                  style: AppText.body(t))
                              : CircularProgressIndicator(color: t.action),
                        )
                      : _body(t, a),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _body(AppTokens t, GymAnalytics a) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        AppSpace.sm,
        AppSpace.lg,
        AppSpace.xxl,
      ),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: StatTile(
                icon: GymIcons.person,
                label: 'أعضاء نشطين',
                value: '${a.activeMembers}',
              ),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: StatTile(
                icon: GymIcons.clock,
                label: 'بيخلصوا خلال أسبوع',
                value: '${a.endingSoon}',
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.lg),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('أعضاء جداد', style: AppText.h2(t, size: 16)),
              const SizedBox(height: 2),
              Text(
                'آخر 6 شهور. العضو بيتحسب في الشهر اللي اشتراكه بدأ فيه أول '
                'مرة، والتجديد مش بيتحسب عضو جديد.',
                style: AppText.caption(t, size: 11),
              ),
              const SizedBox(height: AppSpace.lg),
              _Bars(counts: a.newMembersByMonth, t: t),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.md),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('الأعضاء على الفروع', style: AppText.h2(t, size: 16)),
              const SizedBox(height: 2),
              Text(
                'العضو بيتحسب على الفرع اللي اشترى فيه.',
                style: AppText.caption(t, size: 11),
              ),
              const SizedBox(height: AppSpace.md),
              if (a.membersByBranch.isEmpty)
                Text('مفيش عضو على فرع دلوقتي.',
                    style: AppText.body(t, size: 13))
              else
                for (final GymCount row in a.membersByBranch)
                  _BranchRow(row: row, most: a.membersByBranch.first.value),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.md),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('رجوع الأعضاء', style: AppText.h2(t, size: 16)),
              const SizedBox(height: AppSpace.md),
              Row(
                children: <Widget>[
                  Expanded(
                    child: StatTile(
                      icon: GymIcons.heart,
                      label: 'كمّلوا معاك',
                      value: '${a.renewedMembers}',
                    ),
                  ),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: StatTile(
                      icon: GymIcons.chart,
                      label: 'خلص اشتراكهم ومجددوش',
                      value: '${a.lapsedMembers}',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.sm),
              Text(
                'اللي كمّل معاك: عنده أكتر من اشتراك عندك. '
                'اللي مجددش: كل اشتراكاته خلصت ومفيش واحد ساري.',
                style: AppText.caption(t, size: 11),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.md),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('الحضور النهاردة', style: AppText.h2(t, size: 16)),
              const SizedBox(height: AppSpace.sm),
              Text('${a.checkInsToday} داخل النهاردة',
                  style: AppText.body(t, size: 15)),
              const SizedBox(height: AppSpace.sm),
              Text(
                'ده اللي اتسجل على البوابة النهاردة. مفيش سجل حضور قديم '
                'بيتحفظ، فمفيش رسم بياني للحضور على مدى الأسبوع أو الشهر.',
                style: AppText.caption(t, size: 11),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        Text(
          'كل رقم فوق متحسب من ${a.periodsCounted} سجل اشتراك، وكلها من '
          'البيانات التجريبية زي ما مكتوب فوق. الفلوس وتحويل العروض مش هنا، '
          'لأن مفيش سجل تحصيل بيتكتب في التطبيق.',
          style: AppText.caption(t, size: 11),
        ),
      ],
    );
  }
}

class _Bars extends StatelessWidget {
  const _Bars({required this.counts, required this.t});

  final List<GymCount> counts;
  final AppTokens t;

  @override
  Widget build(BuildContext context) {
    final int most = counts.fold<int>(
        0, (int m, GymCount c) => c.value > m ? c.value : m);
    const double tallest = 96;
    return SizedBox(
      height: tallest + 48,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          for (final GymCount c in counts)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  Text('${c.value}',
                      style: AppText.meta(t, size: 11)),
                  const SizedBox(height: 4),
                  Container(
                    height: most == 0
                        // A month with nothing in it is drawn as an empty
                        // slot: a missing bar reads as a missing month.
                        ? 3
                        : (c.value / most) * tallest,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: c.value == 0 ? t.border : t.action,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(c.label, style: AppText.caption(t, size: 11)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _BranchRow extends StatelessWidget {
  const _BranchRow({required this.row, required this.most});

  final GymCount row;
  final int most;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(row.label, style: AppText.body(t, size: 13)),
              ),
              Text('${row.value}', style: AppText.meta(t, size: 12)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: most == 0 ? 0 : row.value / most,
              minHeight: 6,
              backgroundColor: t.border,
              valueColor: AlwaysStoppedAnimation<Color>(t.action),
            ),
          ),
        ],
      ),
    );
  }
}
