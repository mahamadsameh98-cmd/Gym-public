import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/gym_offer.dart';
import '../../models/nutrition_follow_up.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/demo_note.dart';
import '../../widgets/awaiting_panel.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';
import 'intake_form_screen.dart';
import 'measurements_screen.dart';
import 'weekly_plan_screen.dart';

/// The member's nutrition area. Before the subscription there is only the
/// provider and the subscribe action; after it, three slots open in order:
/// the intake once the provider opens it, then the plan read-only, then the
/// weekly measurements.
class NutritionFollowUpScreen extends StatefulWidget {
  const NutritionFollowUpScreen({
    super.key,
    required this.api,
    this.providerId = 'n-sara',
  });

  final ApiClient api;
  final String providerId;

  @override
  State<NutritionFollowUpScreen> createState() =>
      _NutritionFollowUpScreenState();
}

class _NutritionFollowUpScreenState extends State<NutritionFollowUpScreen> {
  NutritionSubscription? _sub;
  IntakeForm? _intake;

  /// The price this specialist set for herself, read from her own live offer.
  /// No offer means no number: a price the app invented is worse than none.
  GymOffer? _offer;
  bool _loaded = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Why the follow-up screen has nothing to show, when it has nothing.
  String? _error;

  Future<void> _load() async {
    if (_error != null && mounted) {
      setState(() => _error = null);
    }
    try {
      await _loadOnce();
    } catch (error) {
      if (mounted) {
        setState(() => _error = loadSentence(error));
      }
    }
  }

  Future<void> _loadOnce() async {
    final NutritionSubscription? sub =
        await widget.api.nutritionSubscription(widget.providerId);
    GymOffer? offer;
    try {
      final List<GymOffer> offers =
          await widget.api.providerOffers(widget.providerId);
      for (final GymOffer o in offers) {
        if (!o.isExpiredAt(DateTime.now()) && o.priceAfter > 0) {
          offer = o;
          break;
        }
      }
    } on Object {
      offer = null;
    }
    final IntakeForm? form = sub == null
        ? null
        : await widget.api.intake(memberId: 'me', as: Actor.member);
    if (!mounted) {
      return;
    }
    setState(() {
      _sub = sub;
      _intake = form;
      _offer = offer;
      _loaded = true;
    });
  }

  Future<void> _subscribe() async {
    setState(() => _busy = true);
    await widget.api.subscribeToNutrition(widget.providerId);
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: !_loaded
            ? AwaitingPanel(error: _error, onRetry: _load)
            : ListView(
                padding: EdgeInsets.zero,
                children: <Widget>[
                  const DemoNote(),
                  const ScreenHeader(
                    title: 'التغذية',
                    subtitle: 'متابعة مع أخصائي',
                  ),
                  if (_sub == null)
                    ..._beforeSubscribing(t)
                  else
                    ..._afterSubscribing(t),
                ],
              ),
      ),
    );
  }

  List<Widget> _beforeSubscribing(AppTokens t) {
    return <Widget>[
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        child: SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text('سارة منير', style: AppText.h2(t, size: 17)),
                  const Spacer(),
                  const Tag(label: 'موثّق', tone: TagTone.action),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'أخصائي تغذية · المعادي · 7 سنين خبرة',
                style: AppText.meta(t, size: 13),
              ),
              const SizedBox(height: AppSpace.md),
              Row(
                children: <Widget>[
                  GymIcon(GymIcons.star, size: 15, color: t.accent),
                  const SizedBox(width: 4),
                  Text('4.9 · 210 تقييم', style: AppText.caption(t, size: 13)),
                  const Spacer(),
                  if (_offer != null)
                    Text('${egp(_offer!.priceAfter)} / الشهر',
                        style: AppText.label(t, size: 13.5)),
                ],
              ),
            ],
          ),
        ),
      ),
      const SectionHeader(title: 'الاشتراك'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        child: SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'التغذية بتبدأ باشتراك مع الأخصائي. قبل الاشتراك مفيش استمارة ولا خطة ولا قياسات، وبعد الاشتراك الأخصائي هي اللي بتفتح الاستمارة وتكتب خطة الأسبوع.',
                style: AppText.caption(t, size: 13),
              ),
              const SizedBox(height: AppSpace.md),
              AppButton(
                label: 'اشترك مع سارة',
                busy: _busy,
                onPressed: _subscribe,
              ),
            ],
          ),
        ),
      ),
    ];
  }

  List<Widget> _afterSubscribing(AppTokens t) {
    final NutritionSubscription sub = _sub!;
    final bool opened = _intake?.opened ?? false;
    final bool submitted = _intake?.submitted ?? false;
    return <Widget>[
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        child: SurfaceCard(
          child: Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: t.actionSoft,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: GymIcon(GymIcons.nutrition, size: 18, color: t.action),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('اشتراكك مع ${sub.providerName}',
                        style: AppText.label(t, size: 13.5)),
                    Text('${sub.plan} · ${sub.startedOn}',
                        style: AppText.meta(t, size: 13)),
                  ],
                ),
              ),
              const Tag(label: 'نشط', tone: TagTone.action),
            ],
          ),
        ),
      ),
      const SectionHeader(title: 'ملفك'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        child: Column(
          children: <Widget>[
            _slot(
              t,
              title: 'الاستمارة',
              detail: submitted
                  ? 'وصلت للأخصائي، ومش هتتسأل تاني.'
                  : (opened
                      ? 'الأخصائي فتحها لك، املاها مرة واحدة.'
                      : 'الأخصائي لسه ما فتحهاش. مش هتظهر غير لما يفتحها.'),
              state: submitted ? 'خلصت' : (opened ? 'مستنية منك' : 'مقفولة'),
              tone: submitted
                  ? TagTone.neutral
                  : (opened ? TagTone.action : TagTone.neutral),
              // The sheet is the member's first stop, so it is the one slot
              // that has to open. Until tonight it was the only slot with no
              // tap at all: the first thing a member could actually reach was
              // the measurements, which is the reverse of the order.
              onTap: opened || submitted
                  ? () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (BuildContext context) =>
                              IntakeFormScreen(api: widget.api),
                        ),
                      )
                  : null,
            ),
            _slot(
              t,
              title: 'خطة الأسبوع',
              detail: 'الأخصائي بتكتبها وبتعدّلها، وإنت بتشوفها للقراءة بس.',
              state: submitted ? 'متاحة' : 'مقفولة',
              tone: submitted ? TagTone.action : TagTone.neutral,
              onTap: submitted
                  ? () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (BuildContext context) =>
                              WeeklyPlanScreen(api: widget.api),
                        ),
                      )
                  : null,
            ),
            _slot(
              t,
              title: 'القياسات',
              detail: submitted
                  ? 'قراءة كل أسبوع، والاتجاه بيتحسب لوحده.'
                  : 'القياسات بتيجي بعد الاستمارة، عشان الأخصائي يقراها على أساسها.',
              state: submitted ? 'مستنية منك' : 'بعد الاستمارة',
              tone: submitted ? TagTone.action : TagTone.neutral,
              onTap: submitted
                  ? () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (BuildContext context) =>
                              MeasurementsScreen(api: widget.api),
                        ),
                      )
                  : null,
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
          'الترتيب واحد لكل مشترك: الاستمارة، بعدها خطة الأسبوع، بعدها القياسات.',
          style: AppText.meta(t, size: 13),
        ),
      ),
    ];
  }

  Widget _slot(
    AppTokens t, {
    required String title,
    required String detail,
    required String state,
    required TagTone tone,
    VoidCallback? onTap,
  }) {
    final Widget card = SurfaceCard(
      margin: const EdgeInsets.only(bottom: AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(title, style: AppText.label(t, size: 13.5)),
              const Spacer(),
              Tag(label: state, tone: tone),
            ],
          ),
          const SizedBox(height: 2),
          Text(detail, style: AppText.meta(t, size: 13)),
        ],
      ),
    );
    if (onTap == null) {
      return card;
    }
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.cardAll,
      child: card,
    );
  }
}
