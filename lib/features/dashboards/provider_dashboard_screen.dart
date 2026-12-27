import '../loyalty/freeze_settings_screen.dart';
import '../loyalty/gym_points_rules_screen.dart';
import '../community/community_screen.dart';
import 'package:flutter/material.dart';

import '../../models/provider_price.dart';
import 'ad_analytics_screen.dart';
import 'provider_prices_screen.dart';
import 'provider_services_screen.dart';

import '../../data/api_client.dart';
import '../../models/admin_dashboard.dart';
import '../../models/dashboard.dart';
import '../../models/coach_session.dart';
import '../../models/measurements.dart';
import '../../models/provider_dashboard.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/avatar.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/stat_tile.dart';
import '../../widgets/awaiting_panel.dart';
import '../../widgets/demo_note.dart';
import '../../widgets/surface_card.dart';
import 'provider_offers_section.dart';
import 'provider_ads_screen.dart';
import 'provider_photo_card.dart';
import 'provider_location_card.dart';
import '../../widgets/tag.dart';
import 'member_follow_up_screen.dart';
import '../nutrition/member_sheets_screen.dart';

import '../../models/app_notice.dart';
import '../notifications/notice_inbox_screen.dart';


/// The provider's day. A coach works from the sessions booked with them; a
/// nutritionist works from the members who pay them a subscription, because
/// that subscription is what opens the nutrition side at all.
class ProviderDashboardScreen extends StatefulWidget {
  const ProviderDashboardScreen({
    super.key,
    required this.api,
    this.providerId = 'c-ahmed',
    this.onSignOut,
    this.preview = false,
  });

  final ApiClient api;
  final String providerId;

  /// The platform owner looking at this dashboard as its owner sees it. Every
  /// action lands on a note instead of changing the provider's account: a
  /// preview that writes is not a preview.
  final bool preview;

  /// Set when the provider signed in to their own account: the dashboard is
  /// the whole app for them, so it carries the way out.
  final VoidCallback? onSignOut;

  @override
  State<ProviderDashboardScreen> createState() =>
      _ProviderDashboardScreenState();
}

class _ProviderDashboardScreenState extends State<ProviderDashboardScreen> {
  late Future<ProviderDashboard> _data =
      widget.api.providerDashboard(widget.providerId);

  /// The nutritionist's row count comes from the same call the list screen
  /// makes, so the number on the dashboard is the number of rows they will see.
  Future<List<MemberSheet>>? _sheets;

  Future<List<MemberSheet>> get _memberSheets =>
      _sheets ??= widget.api.memberSheets();

  @override
  /// In a preview nothing may change: the owner is looking at the provider's
  /// screen, not acting as the provider.
  void _previewOnly() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('دي معاينة: مش هتغيّر حاجة عند المقدم.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<ProviderDashboard>(
          future: _data,
          builder:
              (BuildContext context, AsyncSnapshot<ProviderDashboard> snap) {
            final ProviderDashboard? d = snap.data;
            if (d == null) {
              // A throw and a slow answer both leave the data null: the panel
              // says which one it is instead of spinning for ever.
              return AwaitingPanel(
                error: snap.hasError ? loadSentence(snap.error!) : null,
                onRetry: () => setState(() {
                  _data = widget.api.providerDashboard(widget.providerId);
                }),
              );
            }
            return ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                // Every member, sheet and number on this dashboard is sample
                // data, so the screen says it before it shows any of it.
                const DemoNote(),
                ScreenHeader(
                  title: _titleFor(d.kind),
                  subtitle: d.providerName,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      NoticeBell(
                          api: widget.api,
                          scope: NoticeScope(
                              d.kind == ProviderKind.coach
                                  ? NoticeRole.coach
                                  : NoticeRole.nutritionist,
                              widget.providerId)),
                      const SizedBox(width: 4),
                      if (d.verified)
                        const Tag(label: 'موثّق', tone: TagTone.action),
                      if (widget.onSignOut != null) ...<Widget>[
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: widget.onSignOut,
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              Icons.logout,
                              size: 18,
                              color: t.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                // A community of followers is a coach's or a gym's idea. A
                // company that sells products has customers, not followers,
                // so the button is not there for it at all.
                if (d.kind != ProviderKind.nutritionist &&
                    d.kind != ProviderKind.supplements)
                  Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: AppButton(
                          label: 'جروبات المتابعين',
                          tone: AppButtonTone.outline,
                          onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                  builder: (_) =>
                                      CommunityScreen(api: widget.api))))),
                if (d.isGym)
                  Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: AppButton(
                          label: 'قواعد نقاط الجيم',
                          tone: AppButtonTone.outline,
                          onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                  builder: (_) => GymPointsRulesScreen(
                                      gymId: widget.providerId))))),
                // What his ads did: how many saw them, how many tapped, and
                // one sentence saying whether that is working.
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: AppButton(
                        key: const Key('provider-ad-analytics-door'),
                        label: 'تحليلات إعلاناتي',
                        tone: AppButtonTone.outline,
                        onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) => AdAnalyticsScreen(
                                    providerId: widget.providerId))))),
                // His price, for every kind: what he charges, what it cost
                // before when he runs an offer, and the unit he charges in.
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: AppButton(
                        key: const Key('provider-prices-door'),
                        label: 'أسعاري',
                        tone: AppButtonTone.outline,
                        onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) => ProviderPricesScreen(
                                    providerId: widget.providerId,
                                    defaultUnit: d.kind == ProviderKind.supplements
                                        ? PriceUnit.piece
                                        : (d.kind == ProviderKind.gym
                                            ? PriceUnit.month
                                            : PriceUnit.session)))))),
                // What he sells, in the list the member books from. Separate
                // from «أسعاري», which is the one price on his card.
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: AppButton(
                        key: const Key('provider-services-door'),
                        label: 'خدماتي',
                        tone: AppButtonTone.outline,
                        onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) => ProviderServicesScreen(
                                    providerId: widget.providerId))))),
                if (d.isGym)
                  Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: AppButton(
                          label: 'تجميد العضوية',
                          tone: AppButtonTone.outline,
                          onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                  builder: (_) => FreezeSettingsScreen(
                                      gymId: widget.providerId))))),
                // The provider's own photo, the same control and the same
                // device storage a gym uses. Its own owner switch decides
                // whether it can be set at all.
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg, AppSpace.md, AppSpace.lg, 0),
                  child: ProviderPhotoCard(
                    api: widget.api,
                    gymId: widget.providerId,
                    gymName: d.providerName,
                    enabled: d.grantOn('photo'),
                  ),
                ),
                if (widget.preview)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.md, vertical: 10),
                      decoration: BoxDecoration(
                        color: t.tint,
                        borderRadius: AppRadius.cardAll,
                        border: Border.all(color: t.border),
                      ),
                      child: Text(
                        'معاينة: دي اللوحة زي ما ${d.providerName} شايفها. '
                        'أي إجراء هنا مش هيتنفذ.',
                        key: const Key('provider-preview-banner'),
                        style: AppText.caption(t, size: 13)
                            .copyWith(color: t.textMuted),
                      ),
                    ),
                  ),
                // The headline numbers are the top of this screen, not a
                // section and not something under the hour-by-hour day: a
                // coach who has to scroll past his whole day to see how many
                // sessions are confirmed has been given a worse dashboard.
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg,
                    AppSpace.md,
                    AppSpace.lg,
                    0,
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: StatTile(
                          icon: GymIcons.person,
                          value: '${d.activeClients}',
                          label: d.peopleFigureLabel(d.activeClients),
                        ),
                      ),
                      const SizedBox(width: AppSpace.md),
                      // Only the kinds with a day to count get the middle
                      // figure: a gym's door and a nutritionist's measurements.
                      // A coach has no sessions and a supplements provider has
                      // no orders any more.
                      if (d.isGym || d.isNutrition) ...<Widget>[
                        Expanded(
                          child: StatTile(
                            icon: d.isNutrition
                                ? GymIcons.nutrition
                                : (d.isGym
                                    ? GymIcons.person
                                    : GymIcons.dumbbell),
                            value: '${d.todayCount}',
                            label: d.todayFigureLabel,
                          ),
                        ),
                        const SizedBox(width: AppSpace.md),
                      ],
                      Expanded(
                        child: StatTile(
                          icon: d.isNutrition ? GymIcons.clock : GymIcons.bell,
                          // The coach's number is the number of cards in
                          // "محتاج انتباهك" below it: two numbers for one fact
                          // that disagree is worse than no number at all.
                          value:
                              '${d.isNutrition ? (d.activeClients - d.todayCount).clamp(0, d.activeClients) : d.alerts.length}',
                          label: d.waitingFigureLabel,
                          accent: true,
                        ),
                      ),
                    ],
                  ),
                ),
                if (d.isEmptyAccount) _firstRun(t, d),
                if (d.isNutrition) ...<Widget>[
                  const SectionHeader(title: 'النهاردة · المتابعات'),
                  Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: SurfaceCard(
                        child: Column(children: <Widget>[
                          for (final m in d.members
                              .where((m) => m.stage != FollowUpStage.planSent))
                            _memberRow(t, m),
                          if (d.members
                              .every((m) => m.stage == FollowUpStage.planSent))
                            Text('مفيش متابعات محتاجة إجراء دلوقتي.',
                                style: AppText.body(t)),
                        ]),
                      )),
                ],
                // The earnings block is absent until there is a real payment
                // record to put in it: a titled block that says it has nothing
                // reads as a broken feature, not an empty one.
                if (d.hasRevenueRecord) ...<Widget>[
                  const SectionHeader(title: 'الإيراد'),
                  Padding(
                      padding:
                          const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                      child: SurfaceCard(
                        child: Text(d.revenueNote, style: AppText.body(t)),
                      )),
                ],
                if (!d.isEmptyAccount && d.isNutrition) ...<Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      AppSpace.md,
                      AppSpace.lg,
                      0,
                    ),
                    child: SurfaceCard(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (BuildContext context) =>
                              MemberSheetsScreen(api: widget.api),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          GymIcon(GymIcons.chart, size: 18, color: t.action),
                          const SizedBox(width: AppSpace.md),
                          Expanded(
                            child: Text(
                              'قياسات الأعضاء',
                              style: AppText.label(t, size: 14),
                            ),
                          ),
                          FutureBuilder<List<MemberSheet>>(
                            future: _memberSheets,
                            builder: (
                              BuildContext context,
                              AsyncSnapshot<List<MemberSheet>> sheets,
                            ) {
                              final int? missing = sheets.data == null
                                  ? null
                                  : sheets.data!
                                      .where((MemberSheet m) =>
                                          !m.submittedThisWeek)
                                      .length;
                              return Text(
                                missing == null
                                    ? 'بيتحمّل'
                                    : _missingLabel(missing),
                                style: AppText.meta(t, size: 13).copyWith(
                                  color: (missing ?? 0) > 0
                                      ? t.accent
                                      : t.textMuted,
                                ),
                              );
                            },
                          ),
                          const SizedBox(width: 6),
                          GymIcon(
                            GymIcons.chevron,
                            size: 14,
                            color: t.textFaint,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      AppSpace.sm,
                      AppSpace.lg,
                      0,
                    ),
                    child: SurfaceCard(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (BuildContext context) =>
                              MemberSheetsScreen(api: widget.api),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          GymIcon(GymIcons.nutrition,
                              size: 18, color: t.action),
                          const SizedBox(width: AppSpace.md),
                          Expanded(
                            child: Text(
                              'خطة الأسبوع',
                              style: AppText.label(t, size: 14),
                            ),
                          ),
                          Text(
                            'إنت اللي بتكتبها',
                            style: AppText.meta(t, size: 13),
                          ),
                          const SizedBox(width: 6),
                          GymIcon(
                            GymIcons.chevron,
                            size: 14,
                            color: t.textFaint,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                // The provider's own location: what the nearby list ranks on.
                // Every provider kind sets it for itself, and a brand-new
                // account sets it before it has members to list.
                const SectionHeader(title: 'مكانك على الخريطة'),
                ProviderLocationCard(
                    api: widget.api, providerId: widget.providerId),
                if (!d.isEmptyAccount && d.members.isNotEmpty)
                  ..._members(t, d),
                // Offers belong to every provider kind, not just a gym. The
                // same record, the same owner switch, the same countdown.
                if (!d.isEmptyAccount)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      AppSpace.md,
                      AppSpace.lg,
                      0,
                    ),
                    child: SurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Text('العروض', style: AppText.h2(t, size: 16)),
                              const Spacer(),
                              Tag(
                                label: d.grantOn('offers') ? 'مفتوح' : 'مقفول',
                                tone: d.grantOn('offers')
                                    ? TagTone.action
                                    : TagTone.neutral,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            d.grantOn('offers')
                                ? (d.isGym
                                    ? 'اكتب عرضك بشرطه وسعره ومدته، وهو اللي هيظهر للاعبين.'
                                    : 'اكتب عرضك بشرطه وسعره ومدته، وهو اللي هيظهر للي بيفتحوا صفحتك.')
                                : 'الإدارة اللي بتفتح خانة العروض. الخانة مقفولة دلوقتي.',
                            style: AppText.caption(t, size: 13),
                          ),
                          const SizedBox(height: AppSpace.sm),
                          ProviderOffersSection(
                            api: widget.api,
                            providerId: widget.providerId,
                            pageNoun:
                                d.isGym ? 'صفحة الجيم' : 'صفحتك',
                            enabled: d.grantOn('offers'),
                            pricesEnabled: d.grantOn('prices'),
                            durationEnabled: d.grantOn('duration'),
                          ),
                        ],
                      ),
                    ),
                  ),
                // A supplements provider runs ads on its own page like a gym
                // does, and writes them with the same composer. This is the
                // entry it was missing: without it the type had ads in the
                // model and nowhere to write one.
                if (!d.isEmptyAccount && d.kind == ProviderKind.supplements)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      AppSpace.md,
                      AppSpace.lg,
                      0,
                    ),
                    child: SurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Text('الإعلانات', style: AppText.h2(t, size: 16)),
                              const Spacer(),
                              Tag(
                                label: d.grantOn('offers') ? 'مفتوح' : 'مقفول',
                                tone: d.grantOn('offers')
                                    ? TagTone.action
                                    : TagTone.neutral,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            d.grantOn('offers')
                                ? 'إعلاناتك على صفحتك، وبتظهر للاعبين اللي بيفتحوا صفحتك بس.'
                                : 'الإدارة اللي بتفتح خانة العروض والإعلانات. الخانة مقفولة دلوقتي.',
                            style: AppText.caption(t, size: 13),
                          ),
                          const SizedBox(height: AppSpace.sm),
                          AppButton(
                            key: const Key('provider-ads-open'),
                            label: 'إدارة الإعلانات',
                            tone: AppButtonTone.outline,
                            onPressed: d.grantOn('offers')
                                ? () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (BuildContext _) =>
                                            ProviderAdsScreen(
                                          providerId: widget.providerId,
                                          enabled: d.grantOn('offers'),
                                          surfaceNoun: 'صفحتك',
                                        ),
                                      ),
                                    )
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ),
                if (!d.isEmptyAccount && d.isGym) ..._today(t, d),
                if (!d.isEmptyAccount && d.alerts.isNotEmpty) ...<Widget>[
                  const SectionHeader(
                      title: 'محتاج انتباهك', meta: 'بيانات تجريبية'),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                    child: Column(
                      children: <Widget>[
                        for (final DashboardAlert a in d.alerts)
                          SurfaceCard(
                            margin: const EdgeInsets.only(bottom: AppSpace.md),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                GymIcon(
                                  a.urgent ? GymIcons.bell : GymIcons.info,
                                  size: 18,
                                  color: a.urgent ? t.accent : t.textMuted,
                                ),
                                const SizedBox(width: AppSpace.md),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        a.title,
                                        style: AppText.label(t, size: 13.5),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        a.detail,
                                        style: AppText.meta(t, size: 13),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                // Only a kind that writes a plan is told that it does: the
                // record decides, so a gym or a supplement company can never
                // inherit a coach's card.
                if (d.planCardTitle != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      AppSpace.sm,
                      AppSpace.lg,
                      AppSpace.xxl,
                    ),
                    child: SurfaceCard(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          // No padlock: this is an ordinary section, not a
                          // feature that needs unlocking.
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(d.planCardTitle!,
                                    style: AppText.label(t, size: 13.5)),
                                const SizedBox(height: 2),
                                Text(d.planCardBody!,
                                    style: AppText.meta(t, size: 13)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _members(AppTokens t, ProviderDashboard d) {
    return <Widget>[
      SectionHeader(
        title: 'المشتركين',
        meta: countLabel(d.members.length, 'مشتركين', 'مشترك', 'مشتركين'),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        child: SurfaceCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: <Widget>[
              for (int i = 0; i < d.members.length; i++) ...<Widget>[
                if (i > 0) Divider(height: 1, color: t.border),
                _memberRow(t, d.members[i]),
              ],
            ],
          ),
        ),
      ),
    ];
  }

  Widget _memberRow(AppTokens t, FollowUpMember m) {
    // Emerald is the app's action colour, so it marks the rows where the next
    // move is the provider's. Everything else stays quiet and lets the label
    // carry the state; gold is kept for the one accented tile and the bell.
    final TagTone tone =
        m.stage.waitingOnMember || m.stage == FollowUpStage.planSent
            ? TagTone.neutral
            : TagTone.action;
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext _) => MemberFollowUpScreen(member: m),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.md,
          vertical: AppSpace.sm,
        ),
        child: Row(
          children: <Widget>[
            MemberAvatar(name: m.name, size: 34),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(m.name, style: AppText.label(t, size: 13.5)),
                  Text(
                    '${m.subscription} · ${m.since}',
                    style: AppText.meta(t, size: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Tag(label: m.stage.chip, tone: tone),
            const SizedBox(width: AppSpace.sm),
            GymIcon(GymIcons.chevron, size: 13, color: t.textMuted),
          ],
        ),
      ),
    );
  }

  List<Widget> _today(AppTokens t, ProviderDashboard d) {
    return <Widget>[
      SectionHeader(
        title: 'النهاردة',
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        child: SurfaceCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: <Widget>[
              for (int i = 0; i < d.today.length; i++) ...<Widget>[
                if (i > 0) Divider(height: 1, color: t.border),
                _sessionRow(t, d.today[i]),
              ],
            ],
          ),
        ),
      ),
    ];
  }

  Widget _sessionRow(AppTokens t, ProviderSession s) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.md,
        vertical: AppSpace.sm,
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: s.done ? t.actionSoft : t.surfaceAlt,
              shape: BoxShape.circle,
            ),
            child: GymIcon(
              s.done ? GymIcons.check : GymIcons.clock,
              size: 15,
              color: s.done ? t.action : t.textMuted,
            ),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(s.memberName, style: AppText.label(t, size: 13.5)),
                Text(
                  '${s.kind} · ${s.place}',
                  style: AppText.meta(t, size: 13),
                ),
              ],
            ),
          ),
          Text(s.time, style: AppText.meta(t, size: 13)),
        ],
      ),
    );
  }

  /// The account the admin has just made: nothing in it yet, and it says so
  /// instead of showing four empty sections.
  Widget _firstRun(AppTokens t, ProviderDashboard d) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        AppSpace.md,
        AppSpace.lg,
        0,
      ),
      child: SurfaceCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            GymIcon(GymIcons.check, size: 18, color: t.action),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('الحساب اتفعّل', style: AppText.label(t, size: 13.5)),
                  const SizedBox(height: 2),
                  Text(
                    d.isNutrition
                        ? 'إنت داخل بحسابك لوحدك. لسه مفيش مشتركين: أول ما حد يشترك معاك هتلاقيه هنا، والاستمارة والخطة والقياسات بيبدأوا من ساعتها.'
                        : 'إنت داخل بحسابك لوحدك. لسه مفيش عملاء ولا حصص: أول ما حد يشترك معاك هتلاقيه هنا، والإيراد بيتحسب من الحصص اللي بتتأكد.',
                    style: AppText.meta(t, size: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A gym account is not a coach: the dashboard says which one this is.
String _titleFor(ProviderKind kind) {
  switch (kind) {
    case ProviderKind.gym:
      return 'لوحة الجيم';
    case ProviderKind.coach:
      return 'لوحة المدرب';
    case ProviderKind.nutritionist:
      return 'لوحة أخصائي التغذية';
    case ProviderKind.supplements:
      return 'لوحة المكملات';
  }
}

/// "3 أعضاء ناقصين" reads better than a bare number, and the singular and dual
/// get their own words so a count of one never reads like a count of many.
String _missingLabel(int n) {
  if (n == 0) {
    return 'الكل سجّل';
  }
  if (n == 1) {
    return 'عضو واحد ناقص';
  }
  if (n == 2) {
    return 'عضوين ناقصين';
  }
  if (n <= 10) {
    return '$n أعضاء ناقصين';
  }
  return '$n عضو ناقص';
}
