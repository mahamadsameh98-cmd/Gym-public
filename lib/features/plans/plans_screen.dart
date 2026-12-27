import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/gym.dart';
import '../../models/plan.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../widgets/screen_header.dart';
import '../../data/auth/guest_scope.dart';
import '../auth/register_gate.dart';
import '../booking/subscription_gate_screen.dart';
import 'widgets/plan_card.dart';

/// The gym's plans with prices, what each includes, and the select action that
/// starts the booking flow.
class PlansScreen extends StatefulWidget {
  const PlansScreen({super.key, required this.api, required this.gymId});

  final ApiClient api;
  final String gymId;

  @override
  State<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends State<PlansScreen> {
  late final Future<_PlansData> _data = _load();

  Future<_PlansData> _load() async {
    final List<Object?> results = await Future.wait(<Future<Object?>>[
      widget.api.gym(widget.gymId),
      widget.api.planOffers(widget.gymId),
    ]);
    return _PlansData(
      gym: results[0] as Gym?,
      offers: results[1] as List<PlanOffer>,
    );
  }

  Future<void> _select(PlanOffer offer) async {
    // A guest reads every plan and every price. Choosing one is the moment the
    // app needs to know who is subscribing.
    if (GuestScope.of(context)) {
      await askToRegister(context, action: 'تشترك');
      return;
    }
    if (!mounted) {
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => SubscriptionGateScreen(
          api: widget.api,
          gymId: widget.gymId,
          planId: offer.plan.id,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<_PlansData>(
          future: _data,
          builder: (BuildContext context, AsyncSnapshot<_PlansData> snap) {
            final _PlansData? data = snap.data;
            if (data == null) {
              if (snap.hasError) {
                return Center(
                  child: Text(
                    'مش قادرين نجيب الخطط دلوقتي',
                    style: AppText.body(t),
                  ),
                );
              }
              return Center(
                child: CircularProgressIndicator(color: t.action),
              );
            }
            return ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                ScreenHeader(
                  title: 'الخطط والأسعار',
                  subtitle: data.gym?.name ?? '',
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: t.tintAlt,
                      borderRadius: AppRadius.cardAll,
                    ),
                    child: Row(
                      children: <Widget>[
                        GymIcon(GymIcons.info, size: 16, color: t.stripText),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'الأسعار بالجنيه المصري وبتحسب من أسعار الجيم نفسه. مفيش رسوم مخفية.',
                            style: TextStyle(
                              color: t.stripText,
                              fontSize: 12,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: <Widget>[
                      for (final PlanOffer offer in data.offers)
                        PlanCard(
                          offer: offer,
                          featured: offer.plan.period == PlanPeriod.monthly,
                          onSelect: () => _select(offer),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                  child: Text(
                    'بتختار الخطة، بعدها الفرع ويوم البداية، وبعدها الدفع.',
                    style: AppText.meta(t, size: 13),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PlansData {
  const _PlansData({required this.gym, required this.offers});

  final Gym? gym;
  final List<PlanOffer> offers;
}
