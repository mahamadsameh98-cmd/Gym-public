import 'dart:typed_data';
import 'dart:async';

import '../loyalty/freeze_settings_screen.dart';
import '../loyalty/gym_points_rules_screen.dart';
import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/admin_dashboard.dart';
import '../../models/dashboard.dart';
import '../../models/gym_offer.dart';
import '../../models/member.dart';
import '../../models/gym_rating.dart';
import '../../models/gym_share.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../util/profile_image.dart';
import '../../widgets/app_button.dart';
import '../../widgets/collapsible_section.dart';
import 'gym_plan_editor_screen.dart';
import 'gym_plans_screen.dart';
import 'gym_ads_tab.dart';
import 'gym_coupons_screen.dart';
import 'gym_analytics_screen.dart';
import 'gym_reviews_screen.dart';
import 'gym_tabs.dart';
import '../../widgets/app_field.dart';
import 'expiring_members_screen.dart';
import 'gym_offer_composer.dart';
import 'gym_amenities_card.dart';
import 'gym_equipment_screen.dart';
import 'gym_branches_section.dart';
import 'widgets/redemption_request_card.dart';
import 'gym_chat_screen.dart';
import 'platform_chat_screen.dart';
import 'gym_hours_card.dart';
import 'gym_prices_card.dart';
import 'provider_offers_section.dart';
import 'provider_photo_card.dart';
import 'gym_ad_composer_screen.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/stat_tile.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

import '../../models/app_notice.dart';
import '../notifications/notice_inbox_screen.dart';

import 'reception_check_in_screen.dart';

/// The gym owner's day: money, who came in, who is about to lapse, and what
/// needs a decision. It reads the same data the member side writes to.
class GymDashboardScreen extends StatefulWidget {
  const GymDashboardScreen({
    super.key,
    required this.api,
    this.gymId = 'iron-house',
    this.preview = false,
    this.initialTab = GymTab.home,
  });

  final ApiClient api;
  final String gymId;

  /// The tab the dashboard opens on. Home everywhere in the app; a preview
  /// route opens straight onto the tab it is there to show.
  final GymTab initialTab;

  /// Opened by the platform owner from a provider's page, so it says so at the
  /// top. It is the same screen the gym sees, with the same switches applied -
  /// a preview that showed more than the gym gets would be a lie.
  final bool preview;

  @override
  State<GymDashboardScreen> createState() => _GymDashboardScreenState();
}

class _GymDashboardScreenState extends State<GymDashboardScreen> {
  late Future<GymDashboard> _data = widget.api.gymDashboard(widget.gymId);

  /// The tab the owner is on. Every function is its own tab, and a staff
  /// member only ever sees the tabs he was granted.
  late GymTab _tab = widget.initialTab;

  /// The search tab's field. It filters the gym's own members as he types; it
  /// writes nothing.
  final TextEditingController _search = TextEditingController();
  late Future<List<Member>> _members = widget.api.gymMembers(widget.gymId);

  /// In a preview nothing may change: the owner is looking at the gym's screen,
  /// not acting as the gym. Any action in preview mode lands here instead.
  void _previewOnly() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('دي معاينة: مش هتغيّر حاجة عند الجيم.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<GymDashboard>(
          future: _data,
          builder: (BuildContext context, AsyncSnapshot<GymDashboard> snap) {
            final GymDashboard? d = snap.data;
            if (d == null) {
              return Center(child: CircularProgressIndicator(color: t.action));
            }
            final List<GymTab> tabs = visibleGymTabs(
              d.grants,
              owner: widget.preview ? false : true,
            );
            final List<GymTab> shown = tabs.isEmpty ? GymTab.values : tabs;
            return Column(
              children: <Widget>[
                GymTabStrip(
                  tabs: shown,
                  current: _tab,
                  onSelect: (GymTab next) => setState(() => _tab = next),
                ),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                            AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
                        child: Text(
                          _tab.explanation,
                          key: Key('gym-tab-explanation-${_tab.name}'),
                          style: AppText.meta(t, size: 13)
                              .copyWith(color: t.textMuted),
                        ),
                      ),
                      if (_tab == GymTab.home) ...<Widget>[
                ScreenHeader(
                    title: 'لوحة الجيم',
                    subtitle: d.gymName,
                    trailing: NoticeBell(
                        api: widget.api,
                        scope: NoticeScope(NoticeRole.gym, widget.gymId))),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
                  child: ProviderPhotoCard(
                    api: widget.api,
                    gymId: widget.gymId,
                    gymName: d.gymName,
                    enabled: d.grantOn('photo'),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
                  child: AppButton(
                    label: 'أرقام الجيم',
                    tone: AppButtonTone.outline,
                    leading: GymIcons.chart,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => GymAnalyticsScreen(
                          api: widget.api,
                          gymId: widget.gymId,
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
                  child: AppButton(
                    label: 'تقييمات الأعضاء',
                    tone: AppButtonTone.outline,
                    leading: GymIcons.star,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => GymReviewsScreen(
                          api: widget.api,
                          gymId: widget.gymId,
                        ),
                      ),
                    ),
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
                      child: Row(
                        children: <Widget>[
                          Icon(Icons.visibility_outlined,
                              size: 16, color: t.textMuted),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'معاينة: دي اللوحة زي ما الجيم شايفها، بنفس الصلاحيات المفتوحة له دلوقتي.',
                              style: AppText.caption(t, size: 13)
                                  .copyWith(color: t.textMuted),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                    child: AppButton(
                        label: 'سجّل دخول بالموبايل',
                        arrow: false,
                        onPressed: widget.preview
                            ? _previewOnly
                            : () => Navigator.of(context)
                                    .push(MaterialPageRoute<void>(
                                  builder: (_) => ReceptionCheckInScreen(
                                      api: widget.api,
                                      gymId: widget.gymId,
                                      onCheckIn: () {
                                        if (mounted)
                                          setState(() {
                                            _data = widget.api
                                                .gymDashboard(widget.gymId);
                                          });
                                      }),
                                )))),
                if (!d.grantOn('stats'))
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        AppSpace.lg, 0, AppSpace.lg, 0),
                    child: SurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text('النهاردة والأرقام',
                                    style: AppText.h2(t, size: 16)),
                              ),
                              const Tag(label: 'مقفول', tone: TagTone.neutral),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'الإدارة اللي بتفتح خانة الإحصائيات والإيراد للجيم. الخانة مقفولة دلوقتي، فمفيش أرقام هنا.',
                            style: AppText.caption(t, size: 13),
                          ),
                        ],
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg, AppSpace.md, AppSpace.lg, 0),
                  child: SurfaceCard(
                    key: const Key('gym-plans-entry'),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (BuildContext _) => GymPlansScreen(
                          api: widget.api,
                          gymId: widget.gymId,
                          gymName: d.gymName,
                        ),
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        GymIcon(GymIcons.card, size: 18, color: t.action),
                        const SizedBox(width: AppSpace.md),
                        Expanded(
                          child: Text('اشتراكك على المنصة',
                              style: AppText.label(t, size: 13.5)),
                        ),
                        Text('الخطط',
                            style: AppText.meta(t, size: 13)),
                        const SizedBox(width: 6),
                        GymIcon(GymIcons.chevron,
                            size: 14, color: t.textFaint),
                      ],
                    ),
                  ),
                ),
                // The expiring count is its own capability's door, so it stays
                // reachable when the statistics section is closed and only
                // «متابعة اللي قرب يخلص» is open.
                if (!d.grantOn('stats') && d.grantOn('expiring'))
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        AppSpace.lg, AppSpace.md, AppSpace.lg, 0),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: StatTile(
                            icon: GymIcons.clock,
                            value: '${d.expiringSoon}',
                            label: 'بيخلص قريب',
                            accent: true,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (BuildContext _) =>
                                    ExpiringMembersScreen(
                                  api: widget.api,
                                  providerId: widget.gymId,
                                  providerName: d.gymName,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (d.grantOn('stats')) ...<Widget>[
                  if (d.grantOn('stats'))
                    SectionHeader(
                      title: 'النهاردة',
                      meta:
                          countLabel(d.bookingsToday, 'اشتراكات', 'اشتراك', 'اشتراكين'),
                    ),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                    child: SurfaceCard(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: <Widget>[
                          if (d.today.isEmpty)
                            Padding(
                                padding: const EdgeInsets.all(AppSpace.md),
                                child: Text(
                                    'مفيش اشتراكات بتبدأ أو دخول متسجل النهاردة.',
                                    style: AppText.body(t))),
                          for (int i = 0; i < d.today.length; i++) ...<Widget>[
                            if (i > 0) Divider(height: 1, color: t.border),
                            _row(t, d.today[i]),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Padding(
                      padding: const EdgeInsets.fromLTRB(
                          AppSpace.lg, AppSpace.md, AppSpace.lg, 0),
                      child: SurfaceCard(
                          child: Text(
                              'الدخول النهاردة غير العدد جوه دلوقتي. العدد جوه مش متاح من غير تسجيل خروج.',
                              style: AppText.body(t)))),
                  Padding(
                      padding: const EdgeInsets.fromLTRB(
                          AppSpace.lg, AppSpace.md, AppSpace.lg, 0),
                      child: SurfaceCard(
                          child: Text(
                              // What the bookings on record actually collected
                              // online. Zero says nothing was collected, and it
                              // never guesses at a number.
                              d.onlineCollectedThisMonth > 0
                                  ? 'محصّل أونلاين الشهر ده: ${egp(d.onlineCollectedThisMonth)}، من الاشتراكات المتسجلة على الجهاز.'
                                  : 'مفيش تحصيل أونلاين متسجل الشهر ده.',
                              style: AppText.body(t)))),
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
                            icon: GymIcons.check,
                            value: '${d.checkInsToday}',
                            label: 'داخلين النهاردة',
                          ),
                        ),
                        const SizedBox(width: AppSpace.md),
                        Expanded(
                          child: StatTile(
                            icon: GymIcons.person,
                            value: '${d.activeMembers}',
                            label: 'أعضاء نشطين',
                          ),
                        ),
                        const SizedBox(width: AppSpace.md),
                        Expanded(
                          child: StatTile(
                            icon: GymIcons.clock,
                            value: '${d.expiringSoon}',
                            label: 'بيخلص قريب',
                            accent: true,
                            // The number opens the members it counts, when the
                            // owner has opened that capability.
                            onTap: d.grantOn('expiring')
                                ? () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (BuildContext _) =>
                                            ExpiringMembersScreen(
                                          api: widget.api,
                                          providerId: widget.gymId,
                                          providerName: d.gymName,
                                        ),
                                      ),
                                    )
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: AppButton(
                          label: 'قواعد نقاط الجيم',
                          tone: AppButtonTone.outline,
                          onPressed: widget.preview
                              ? _previewOnly
                              : () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                      builder: (_) => GymPointsRulesScreen(
                                          gymId: widget.gymId))))),
                  Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: AppButton(
                          label: 'تجميد العضوية',
                          tone: AppButtonTone.outline,
                          onPressed: widget.preview
                              ? _previewOnly
                              : () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                      builder: (_) => FreezeSettingsScreen(
                                          gymId: widget.gymId))))),
                ],
                const SectionHeader(title: 'رسايل الأعضاء'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: AppButton(
                    key: const Key('gym-open-member-chat'),
                    label: 'محادثات الأعضاء المشتركين',
                    arrow: false,
                    expand: false,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => GymChatScreen(
                          api: widget.api,
                          gymId: widget.gymId,
                          gymName: d.gymName,
                        ),
                      ),
                    ),
                  ),
                ),
                const SectionHeader(title: 'كلّم المنصة'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: AppButton(
                    key: const Key('gym-open-platform-chat'),
                    label: 'افتح المحادثة',
                    arrow: false,
                    expand: false,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => PlatformChatScreen(
                          api: widget.api,
                          gymId: widget.gymId,
                          title: 'المنصة',
                        ),
                      ),
                    ),
                  ),
                ),
                CollapsibleSection(
                  title: 'تحويل النجوم',
                  child: RedemptionRequestCard(
                      api: widget.api, gymId: widget.gymId),
                ),
                CollapsibleSection(
                  title: 'كود المشاركة',
                  child: _GymShareCard(api: widget.api, gymId: widget.gymId),
                ),
                CollapsibleSection(
                  title: 'تقييمات الأعضاء',
                  child: _GymRatingsTile(api: widget.api, gymId: widget.gymId),
                ),
                const SectionHeader(title: 'محتاج انتباهك'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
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
                                  crossAxisAlignment: CrossAxisAlignment.start,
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
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg,
                    AppSpace.sm,
                    AppSpace.lg,
                    0,
                  ),
                  child: Column(
                    children: <Widget>[
                      GymPricesCard(
                        api: widget.api,
                        gymId: widget.gymId,
                        enabled: d.grantOn('prices'),
                      ),
                      const SizedBox(height: AppSpace.md),
                      GymAmenitiesCard(
                        api: widget.api,
                        gymId: widget.gymId,
                        enabled: d.grantOn('amenities'),
                      ),
                      const SizedBox(height: AppSpace.md),
                      GymHoursCard(
                        api: widget.api,
                        gymId: widget.gymId,
                        enabled: d.grantOn('hours'),
                      ),
                      const SizedBox(height: AppSpace.md),
                      GymBranchesSection(
                        api: widget.api,
                        gymId: widget.gymId,
                        enabled: d.grantOn('branches'),
                        gymGrants: <ProviderGrant>[
                          for (final ProviderGrant g
                              in grantsFor(ProviderKind.gym))
                            if (d.grantOn(g.key)) g,
                        ],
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
                  child: SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text('العروض',
                                  style: AppText.h2(t, size: 16)),
                            ),
                            Tag(
                              label: d.offersEnabled ? 'مفتوح' : 'مقفول',
                              tone: d.offersEnabled
                                  ? TagTone.action
                                  : TagTone.neutral,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        // The switch is the owner's, and it is real. What is
                        // not built yet is the composer behind it, so the card
                        // does not promise a control that is not there.
                        Text(
                          d.offersEnabled
                              ? 'خانة العروض مفتوحة للجيم. اكتب عرضك بشرطه، وهو اللي هيظهر للاعبين.'
                              : 'الإدارة اللي بتفتح خانة العروض للجيم. الخانة مقفولة دلوقتي.',
                          style: AppText.caption(t, size: 13),
                        ),
                        const SizedBox(height: AppSpace.sm),
                        ProviderOffersSection(
                          api: widget.api,
                          providerId: widget.gymId,
                          enabled: d.offersEnabled,
                          pricesEnabled: d.grantOn('prices'),
                          durationEnabled: d.grantOn('duration'),
                        ),
                        const SizedBox(height: AppSpace.md),
                        // The sponsored ads are the platform's, not the gym's:
                        // the owner writes them in the admin panel. A gym that
                        // could buy its own place on the home screen is a gym
                        // writing the news.
                        Text(
                          'الإعلانات الممولة بيكتبها فريق المنصة، مش الجيم.',
                          style: AppText.caption(t, size: 13)
                              .copyWith(color: t.textMuted),
                        ),
                      ],
                    ),
                  ),
                ),
                      ],   // the home tab's own blocks
                      if (_tab != GymTab.home) ..._tabBody(t, d),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Search inside the gym: a member by name, phone or card code. It reads and
  /// nothing else, which is what the tab says it does.
  List<Widget> _searchBody(AppTokens t) {
    final String needle = _search.text.trim();
    return <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpace.lg, AppSpace.sm, AppSpace.lg, 0),
        child: AppTextField(
          key: const Key('gym-search-field'),
          controller: _search,
          label: 'دوّر على عضو',
          hint: 'اسم أو موبايل أو كود العضوية',
          onChanged: (_) => setState(() {}),
        ),
      ),
      const SizedBox(height: AppSpace.md),
      FutureBuilder<List<Member>>(
        future: _members,
        builder:
            (BuildContext context, AsyncSnapshot<List<Member>> snap) {
          if (snap.connectionState != ConnectionState.done) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.xl),
              child: Center(child: CircularProgressIndicator(color: t.action)),
            );
          }
          final List<Member> all = snap.data ?? const <Member>[];
          final List<Member> hits = needle.isEmpty
              ? all
              : all
                  .where((Member m) =>
                      m.name.contains(needle) ||
                      m.phone.contains(needle) ||
                      m.memberCode.toLowerCase().contains(needle.toLowerCase()))
                  .toList();
          if (hits.isEmpty) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: SurfaceCard(
                child: Text(
                  all.isEmpty
                      ? 'مفيش أعضاء على الجيم ده لسه.'
                      : 'مفيش عضو بالاسم أو الرقم ده.',
                  key: const Key('gym-search-empty'),
                  style: AppText.caption(t, size: 13),
                ),
              ),
            );
          }
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
            child: SurfaceCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: <Widget>[
                  for (final Member m in hits)
                    ListTile(
                      key: Key('gym-search-hit-${m.id}'),
                      title: Text(m.name, style: AppText.label(t, size: 13.5)),
                      subtitle: Text(
                        '${ltr(m.phone.isEmpty ? m.memberCode : m.phone)} · '
                        '${countLabel(m.visitsThisMonth, 'زيارات', 'زيارة', 'زيارتين')} الشهر ده',
                        style: AppText.meta(t, size: 13),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
      const SizedBox(height: AppSpace.xl),
    ];
  }

  /// The settings tab: one row per thing that can be set, each opening its own
  /// small screen and coming back here. A row with nothing behind it says so
  /// instead of opening a blank page.
  List<Widget> _settingsBody(AppTokens t, GymDashboard d) {
    Widget row(String key, String label, String note, VoidCallback? onTap) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.sm),
        child: SurfaceCard(
          child: InkWell(
            key: Key('gym-setting-$key'),
            onTap: onTap,
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(label, style: AppText.label(t, size: 13.5)),
                      const SizedBox(height: 2),
                      Text(note, style: AppText.meta(t, size: 13)),
                    ],
                  ),
                ),
                // Only a row that opens something carries the arrow: an
                // arrow on a row that does nothing promises a screen.
                if (onTap != null)
                  GymIcon(GymIcons.chevron,
                      size: 14, color: t.textMuted, flip: true),
              ],
            ),
          ),
        ),
      );
    }

    return <Widget>[
      const SizedBox(height: AppSpace.sm),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        child: Column(
          children: <Widget>[
            row(
              'hours',
              'المواعيد',
              'مواعيد فتح وقفل الفرعين، وكل فرع لوحده.',
              () => _openCard(
                'المواعيد',
                GymHoursCard(
                  api: widget.api,
                  gymId: widget.gymId,
                  enabled: d.grantOn('hours'),
                ),
              ),
            ),
            row(
              'amenities',
              'المرافق',
              'اللي موجود في الجيم: ساونا، بيسين، باركنج.',
              () => _openCard(
                'المرافق',
                GymAmenitiesCard(
                  api: widget.api,
                  gymId: widget.gymId,
                  enabled: d.grantOn('amenities'),
                ),
              ),
            ),
            row(
              'equipment',
              'الأجهزة',
              'كل جهاز في الجيم، وبيشتغل على أنهي عضلات.',
              () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (BuildContext _) =>
                    GymEquipmentScreen(gymId: widget.gymId),
              )),
            ),
            row(
              'photo',
              'صورة الجيم',
              'الصورة اللي بتظهر للاعبين على صفحة الجيم.',
              () => _openCard(
                'صورة الجيم',
                ProviderPhotoCard(
                  api: widget.api,
                  gymId: widget.gymId,
                  gymName: d.gymName,
                  enabled: d.grantOn('photo'),
                ),
              ),
            ),
            row(
              'points',
              'قواعد النقاط',
              'كل ما العضو ياخد نقط، وإيه اللي بيفتحه.',
              () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (BuildContext _) =>
                    GymPointsRulesScreen(gymId: widget.gymId),
              )),
            ),
            row(
              'freeze',
              'تجميد العضوية',
              'أقصى مدة تجميد، وهل التجميد بيستهلك أيام الاشتراك.',
              () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (BuildContext _) =>
                    FreezeSettingsScreen(gymId: widget.gymId),
              )),
            ),
            // Staff permissions are per branch, because a cashier at one
            // branch is not staff at the other: the row opens the branches tab
            // rather than pretending a gym-wide switch exists.
            row(
              'staff',
              'صلاحيات الموظفين',
              'بتتظبط جوه كل فرع، من تاب الفروع.',
              () => setState(() => _tab = GymTab.branches),
            ),
            row(
              'branches',
              'الفروع',
              'تفتح من تاب الفروع، ومعاها كل فرع ببياناته.',
              () => setState(() => _tab = GymTab.branches),
            ),
            row(
              'plans',
              'الخطط والأسعار',
              'تفتح من تاب الخطط.',
              () => setState(() => _tab = GymTab.plans),
            ),
            row(
              'subscription',
              'اشتراكك في المنصة',
              'المدة المدفوعة والفترة المجانية بيظبطهم صاحب المنصة، '
                  'ومش بتتعدل من هنا.',
              null,
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpace.xl),
    ];
  }

  /// A card that lives on another tab, opened on its own so the gym can set it
  /// and come back to where it was.
  void _openCard(String title, Widget card) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (BuildContext _) => Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.only(bottom: AppSpace.xl),
            children: <Widget>[
              ScreenHeader(title: title),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                child: card,
              ),
            ],
          ),
        ),
      ),
    ));
  }

  /// The body of a tab other than the home one. Each returns its own blocks;
  /// a tab whose screen is not built yet says what lands there instead of
  /// showing a control that does nothing.
  List<Widget> _tabBody(AppTokens t, GymDashboard d) {
    switch (_tab) {
      case GymTab.home:
        return const <Widget>[];
      case GymTab.branches:
        return <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpace.lg, AppSpace.sm, AppSpace.lg, 0),
            child: Column(
              children: <Widget>[
                GymPricesCard(
                  api: widget.api,
                  gymId: widget.gymId,
                  enabled: d.grantOn('prices'),
                ),
                const SizedBox(height: AppSpace.md),
                GymAmenitiesCard(
                  api: widget.api,
                  gymId: widget.gymId,
                  enabled: d.grantOn('amenities'),
                ),
                const SizedBox(height: AppSpace.md),
                GymHoursCard(
                  api: widget.api,
                  gymId: widget.gymId,
                  enabled: d.grantOn('hours'),
                ),
                const SizedBox(height: AppSpace.md),
                GymBranchesSection(
                  api: widget.api,
                  gymId: widget.gymId,
                  enabled: d.grantOn('branches'),
                  gymGrants: <ProviderGrant>[
                    for (final ProviderGrant g in grantsFor(ProviderKind.gym))
                      if (d.grantOn(g.key)) g,
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.xl),
        ];
      case GymTab.offers:
        return <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpace.lg, AppSpace.sm, AppSpace.lg, 0),
            child: SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  ProviderOffersSection(
                    api: widget.api,
                    providerId: widget.gymId,
                    enabled: d.offersEnabled,
                    pricesEnabled: d.grantOn('prices'),
                    durationEnabled: d.grantOn('duration'),
                  ),
                  const SizedBox(height: AppSpace.md),
                  Text(
                    'الإعلانات الممولة بيكتبها فريق المنصة، مش الجيم.',
                    style: AppText.caption(t, size: 13)
                        .copyWith(color: t.textMuted),
                  ),
                  const SizedBox(height: AppSpace.md),
                  // A discount code is his own: he writes it here, the member
                  // types it when he subscribes, and it works on this gym's
                  // plans only.
                  SurfaceCard(
                    key: const Key('gym-coupons-entry'),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (BuildContext _) => GymCouponsScreen(
                          gymId: widget.gymId,
                          gymName: d.gymName,
                        ),
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        GymIcon(GymIcons.card, size: 18, color: t.action),
                        const SizedBox(width: AppSpace.md),
                        Expanded(
                          child: Text('كوبونات الخصم',
                              style: AppText.label(t, size: 13.5)),
                        ),
                        GymIcon(GymIcons.chevron, size: 14, color: t.textFaint),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpace.xl),
        ];
      case GymTab.plans:
        return <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpace.lg, AppSpace.sm, AppSpace.lg, 0),
            child: SurfaceCard(
              key: const Key('gym-plans-tab-entry'),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (BuildContext _) => GymPlansScreen(
                    api: widget.api,
                    gymId: widget.gymId,
                    gymName: d.gymName,
                  ),
                ),
              ),
              child: Row(
                children: <Widget>[
                  GymIcon(GymIcons.card, size: 18, color: t.action),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: Text('خطط الجيم على المنصة',
                        style: AppText.label(t, size: 13.5)),
                  ),
                  GymIcon(GymIcons.chevron, size: 14, color: t.textFaint),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpace.lg, 0, AppSpace.lg, 0),
            child: SurfaceCard(
              key: const Key('gym-plans-editor-entry'),
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (BuildContext _) => GymPlanEditorScreen(
                      api: widget.api,
                      gymId: widget.gymId,
                      gymName: d.gymName,
                    ),
                  ),
                );
                if (!mounted) {
                  return;
                }
                setState(() => _data = widget.api.gymDashboard(widget.gymId));
              },
              child: Row(
                children: <Widget>[
                  GymIcon(GymIcons.card, size: 18, color: t.action),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: Text('خطط العضو وأسعارها',
                        style: AppText.label(t, size: 13.5)),
                  ),
                  GymIcon(GymIcons.chevron, size: 14, color: t.textFaint),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
            child: Text(
              'الخطط اللي بتكتبها هنا هي اللي العضو بيشوفها على صفحة جيمك. '
              'اللي فوق خطط المنصة اللي الجيم بيدفع عليها.',
              key: const Key('gym-plans-tab-note'),
              style: AppText.meta(t, size: 13).copyWith(color: t.textMuted),
            ),
          ),
          const SizedBox(height: AppSpace.xl),
        ];
      case GymTab.cashier:
        return <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpace.lg, AppSpace.sm, AppSpace.lg, 0),
            child: SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('مطلوب تحصيله', style: AppText.h2(t, size: 15)),
                  const SizedBox(height: 6),
                  Text(
                    'مفيش اشتراك متسجل ومستني تحصيل لحد دلوقتي. '
                    'أول ما يتسجل اشتراك من غير دفع، هيظهر هنا باللي عليه.',
                    key: const Key('cashier-owed-empty'),
                    style: AppText.caption(t, size: 13),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
            child: SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('محصّل النهاردة', style: AppText.h2(t, size: 15)),
                  const SizedBox(height: 6),
                  Text(
                    'مفيش تحصيل متسجل النهاردة. كل تحصيل بيتسجل باسم اللي حصّله ووقته، '
                    'وسلام الوردية بيقارن اللي في الدرج باللي اتسجل.',
                    key: const Key('cashier-collected-empty'),
                    style: AppText.caption(t, size: 13),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpace.xl),
        ];
      case GymTab.search:
        return _searchBody(t);
      case GymTab.ads:
        return <Widget>[
          GymAdsTab(gymId: widget.gymId, enabled: d.grantOn('offers')),
        ];
      case GymTab.settings:
        return _settingsBody(t, d);
      case GymTab.subscriptions:
      case GymTab.members:
      case GymTab.notifications:
        return <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
            child: SurfaceCard(
              child: Text(
                'القسم ده لسه بيتبني، ومفيش فيه زرار بيعمل حاجة لحد ما يخلص.',
                key: Key('gym-tab-pending-${_tab.name}'),
                style: AppText.caption(t, size: 13),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.xl),
        ];
    }
  }

  Widget _row(AppTokens t, DashboardBooking b) {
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
              color: b.checkedIn ? t.actionSoft : t.surfaceAlt,
              shape: BoxShape.circle,
            ),
            child: GymIcon(
              b.checkedIn ? GymIcons.check : GymIcons.clock,
              size: 15,
              color: b.checkedIn ? t.action : t.textMuted,
            ),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(b.memberName, style: AppText.label(t, size: 13.5)),
                Text(
                  '${b.planName} · ${b.code}',
                  style: AppText.meta(t, size: 13),
                ),
              ],
            ),
          ),
          Text(
            b.time,
            style: AppText.meta(t, size: 13),
          ),
        ],
      ),
    );
  }
}

/// The gym's own offers: what it wrote, plus the door to write one.
///
/// Both live behind the owner's switch. When it is off the section says so and
/// offers nothing to press, because a control that refuses is worse than no
/// control at all.


/// How many members rated this gym and what they gave it on average.
///
/// The same ratings the member sees on the gym page, counted here: a removed
/// rating leaves both views at once.
class _GymRatingsTile extends StatelessWidget {
  const _GymRatingsTile({required this.api, required this.gymId});

  final ApiClient api;
  final String gymId;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return FutureBuilder<List<GymRating>>(
      future: api.gymRatings(gymId),
      builder: (BuildContext context, AsyncSnapshot<List<GymRating>> snap) {
        final List<GymRating>? rows = snap.data;
        if (rows == null) {
          return const SizedBox.shrink();
        }
        final String average = rows.isEmpty
            ? '—'
            : (rows.map((GymRating r) => r.stars).reduce((int a, int b) => a + b) /
                    rows.length)
                .toStringAsFixed(1);
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
          child: SurfaceCard(
            child: Row(
              children: <Widget>[
                Expanded(
                  child: StatTile(
                    icon: GymIcons.star,
                    value: average,
                    label: 'متوسط التقييم',
                  ),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: StatTile(
                    icon: GymIcons.person,
                    value: '${rows.length}',
                    label: 'تقييم',
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}


/// The gym's own share code, who joined with it, and the points it has given
/// each of them from its own rules.
class _GymShareCard extends StatefulWidget {
  const _GymShareCard({required this.api, required this.gymId});

  final ApiClient api;
  final String gymId;

  @override
  State<_GymShareCard> createState() => _GymShareCardState();
}

class _GymShareCardState extends State<_GymShareCard> {
  late Future<List<Object>> _data = _load();
  String _error = '';

  Future<List<Object>> _load() async {
    final String code = await widget.api.gymShareCode(widget.gymId);
    final List<GymShareSignup> rows =
        await widget.api.gymShareSignups(widget.gymId);
    return <Object>[code, rows];
  }

  Future<void> _reward(GymShareSignup row) async {
    try {
      await widget.api.rewardGymShareMember(
          gymId: widget.gymId, email: row.email, points: 20);
      if (mounted) {
        setState(() => _data = _load());
      }
    } on StateError catch (e) {
      if (mounted) {
        setState(() => _error = e.message);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return FutureBuilder<List<Object>>(
      future: _data,
      builder: (BuildContext context, AsyncSnapshot<List<Object>> snap) {
        final List<Object>? data = snap.data;
        if (data == null) {
          return const SizedBox.shrink();
        }
        final String code = data[0] as String;
        final List<GymShareSignup> rows = data[1] as List<GymShareSignup>;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
          child: SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('كود الجيم', style: AppText.meta(t, size: 13)),
                const SizedBox(height: 2),
                Text(code,
                    key: const Key('gym-share-code'),
                    textDirection: TextDirection.ltr,
                    style: AppText.label(t, size: 16)),
                const SizedBox(height: 8),
                Text(
                  rows.isEmpty
                      ? 'لسه محدش دخل بكود الجيم.'
                      : '${rows.length} دخلوا بكودك',
                  key: const Key('gym-share-count'),
                  style: AppText.meta(t, size: 13),
                ),
                for (final GymShareSignup r in rows) ...<Widget>[
                  Divider(height: 18, color: t.border),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(r.name.isEmpty ? r.email : r.name,
                                style: AppText.label(t, size: 13)),
                            Text(
                              r.points == 0
                                  ? 'لسه ماخدش نقاط'
                                  : 'خد ${r.points} نقطة',
                              style: AppText.meta(t, size: 13),
                            ),
                          ],
                        ),
                      ),
                      AppButton(
                        label: 'ديله نقاط',
                        arrow: false,
                        expand: false,
                        onPressed: () => _reward(r),
                      ),
                    ],
                  ),
                ],
                if (_error.isNotEmpty)
                  Text(_error,
                      key: const Key('gym-share-error'),
                      style: AppText.meta(t, size: 13)
                          .copyWith(color: t.danger)),
              ],
            ),
          ),
        );
      },
    );
  }
}
