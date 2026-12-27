import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

/// "الاشتراك": the premium offer. Reads the plans the api already knows and
/// presents them; nothing here charges anything.
class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  int _selected = 1;

  static const List<String> _periods = <String>['شهر', '3 شهور', 'سنة'];
  static const List<int> _prices = <int>[299, 799, 2499];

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
            const ScreenHeader(
                title: 'Forma Radar Premium', subtitle: 'اشتراك واحد لكل الجيمات'),
            _hero(t),
            const SectionHeader(title: 'المميزات'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: SurfaceCard(
                child: Column(
                  children: <Widget>[
                    _feature(t, 'دخول غير محدود في كل الفروع'),
                    _feature(t, 'خطة تمرين وتغذية مخصصة'),
                    _feature(t, 'خصم 15% على اشتراك الجيم'),
                    _feature(t, 'إلغاء في أي وقت', last: true),
                  ],
                ),
              ),
            ),
            const SectionHeader(title: 'اختار المدة'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: Row(
                children: List<Widget>.generate(_periods.length, (int i) {
                  final bool on = i == _selected;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsetsDirectional.only(
                        end: i == _periods.length - 1 ? 0 : AppSpace.sm,
                      ),
                      child: InkWell(
                        borderRadius: AppRadius.pillAll,
                        onTap: () => setState(() => _selected = i),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            color: on ? t.actionSoft : t.card,
                            borderRadius: AppRadius.pillAll,
                            border: Border.all(
                              color: on ? t.action : t.border,
                              width: on ? 1.4 : 1,
                            ),
                          ),
                          child: Column(
                            children: <Widget>[
                              Text(
                                _periods[i],
                                style: AppText.label(t, size: 13.5).copyWith(
                                  color: on ? t.action : t.text,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                egp(_prices[i]),
                                style: AppText.caption(t, size: 13),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(height: AppSpace.lg),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: Text(
                'يتجدد تلقائياً. تقدر تلغي في أي وقت من الإعدادات.',
                style: AppText.caption(t, size: 13),
              ),
            ),
            const SizedBox(height: AppSpace.xxl),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.lg,
          AppSpace.md,
          AppSpace.lg,
          AppSpace.lg,
        ),
        decoration: BoxDecoration(
          color: t.background,
          border: Border(top: BorderSide(color: t.border)),
        ),
        child: SafeArea(
          top: false,
          child: AppButton(
            label: 'اشترك بـ ${egp(_prices[_selected])}',
            arrow: false,
            height: 56,
            onPressed: () {},
          ),
        ),
      ),
    );
  }

  Widget _hero(AppTokens t) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
      padding: const EdgeInsets.all(AppSpace.xl),
      decoration: BoxDecoration(
        gradient: AppGradients.hero(t),
        borderRadius: AppRadius.cardAll,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const GymIcon(GymIcons.star,
                  size: 16, color: Colors.white, filled: true),
              const SizedBox(width: 6),
              Text(
                'premium',
                style: AppText.overline(t).copyWith(color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            'كل حاجة في مكان واحد',
            style: AppText.h1(t, size: 23).copyWith(color: Colors.white),
          ),
          const SizedBox(height: 6),
          Text(
            'دخول، تمارين، وتغذية من غير حدود.',
            style: AppText.body(t, size: 13).copyWith(color: t.onBannerMuted),
          ),
        ],
      ),
    );
  }

  Widget _feature(AppTokens t, String label, {bool last = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : AppSpace.md),
      child: Row(
        children: <Widget>[
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: t.actionSoft,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: GymIcon(GymIcons.check,
                  size: 12, color: t.action, strokeWidth: 2.6),
            ),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(child: Text(label, style: AppText.body(t, size: 13.5))),
        ],
      ),
    );
  }
}
