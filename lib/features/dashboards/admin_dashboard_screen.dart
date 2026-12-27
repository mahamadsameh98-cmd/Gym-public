import '../community/community_screen.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/ad.dart';
import '../../models/admin_dashboard.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import 'platform_seed_card.dart';
import 'platform_subscriptions_screen.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/collapsible_section.dart';
import '../../widgets/app_field.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/stat_tile.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';
import 'provider_review_screen.dart';
import 'provider_detail_screen.dart';
import 'provider_list_screen.dart';
import 'grants_preview_panel.dart';
import 'gym_ad_composer_screen.dart';

import '../../models/app_notice.dart';
import '../notifications/notice_inbox_screen.dart';

import 'platform_search_screen.dart';
import 'widgets/platform_cut_card.dart';
import 'widgets/ratings_review_card.dart';
import 'widgets/redemption_review_card.dart';
import 'widgets/broadcast_composer_card.dart';

/// The platform from the inside: the review queue, the providers who pay,
/// and who sits in the promoted slot on the member's home.
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  AdminDashboard? _data;
  late Future<List<SponsoredAd>> _adsToday = widget.api.allAds();
  List<ProviderInvite> _invites = <ProviderInvite>[];

  /// Why the numbers are not here, in one sentence. A screen that waits is
  /// only honest while it is still waiting: an account without the grant, a
  /// dropped connection and a call that never comes back all look the same as
  /// loading, so each one ends in a sentence and a way to try again instead of
  /// a spinner that never stops.
  String? _error;

  /// The longest a panel may sit on its spinner before it says it could not
  /// fetch. A number that arrives after this is still taken; this only decides
  /// when the screen stops pretending it is about to paint.
  static const Duration _patience = Duration(seconds: 20);

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _sentenceFor(Object error) {
    if (error is StateError) {
      // The mock and the server both answer a caller without the grant with
      // the reason itself, so it is shown rather than replaced.
      return error.message;
    }
    if (error is TimeoutException) {
      return 'المنصة بطّأت ومردّتش في الوقت. حاول تاني بعد شوية.';
    }
    return 'مقدرناش نجيب أرقام المنصة دلوقتي. اتأكد من الاتصال وحاول تاني.';
  }

  Future<void> _load() async {
    if (mounted && _error != null) {
      setState(() => _error = null);
    }
    try {
      final AdminDashboard d = await widget.api.adminDashboard().timeout(_patience);
      final List<ProviderInvite> invites =
          await widget.api.providerInvites().timeout(_patience);
      if (!mounted) {
        return;
      }
      setState(() {
        _data = d;
        _invites = invites;
        _adsToday = widget.api.allAds();
        _error = null;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _error = _sentenceFor(error));
    }
  }

  Future<void> _invite() async {
    final ProviderInvite? made = await showModalBottomSheet<ProviderInvite>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) => ProviderInviteSheet(api: widget.api),
    );
    if (made == null || !mounted) {
      return;
    }
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('اتبعتت الدعوة لـ ${made.email}. بيدخل بإيميله ويوصل '
              'لوحة ${made.kind.label} على طول.'),
        ),
      );
    }
  }

  /// The ad list, reloaded after the platform switches an ad on or off.
  late Future<List<SponsoredAd>> _ads = widget.api.allAds();

  Future<void> _applyAd(Future<SponsoredAd> Function() action) async {
    await action();
    if (!mounted) {
      return;
    }
    setState(() => _ads = widget.api.allAds());
  }

  Future<void> _apply(Future<AdminDashboard> Function() action) async {
    final AdminDashboard d = await action();
    if (!mounted) {
      return;
    }
    setState(() => _data = d);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final AdminDashboard? d = _data;
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: d == null
            ? _waiting(t)
            : ListView(
                padding: EdgeInsets.zero,
                children: <Widget>[
                  ScreenHeader(
                      title: 'لوحة الإدارة',
                      subtitle: 'المنصة',
                      trailing: NoticeBell(
                          api: widget.api,
                          scope:
                              const NoticeScope(NoticeRole.admin, 'platform'))),
                  Padding(
                      padding:
                          const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                      child: AppButton(
                          label: 'بحث المنصة',
                          tone: AppButtonTone.outline,
                          onPressed: () => Navigator.of(context)
                                  .push(MaterialPageRoute<void>(
                                builder: (_) =>
                                    PlatformSearchScreen(api: widget.api),
                              )))),
                  Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: AppButton(
                          label: 'إدارة الجروبات',
                          tone: AppButtonTone.outline,
                          onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                  builder: (_) =>
                                      CommunityScreen(api: widget.api))))),
                  const SectionHeader(title: 'النهاردة'),
                  // The sentence and the queue are one block: a closed header
                  // with its list still lying under it is worse than no fold at
                  // all.
                  _section('طلبات المقدمين', meta: countLabel(d.pendingCount, 'طلبات', 'طلب', 'طلبين'), child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                            AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
                        child: Text('مقدمين قدموا بنفسهم ومستنيين موافقتك.',
                            style: AppText.meta(t, size: 13)),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: AppSpace.lg),
                        child: d.applications.isEmpty
                            ? SurfaceCard(
                                child: Text(
                                  'مفيش طلبات مستنية. أي مقدم جديد هيظهر هنا الأول.',
                                  style: AppText.caption(t, size: 13),
                                ),
                              )
                            : SurfaceCard(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 4),
                                child: Column(
                                  children: <Widget>[
                                    for (int i = 0;
                                        i < d.applications.length;
                                        i++) ...<Widget>[
                                      if (i > 0)
                                        Divider(height: 1, color: t.border),
                                      _applicationRow(t, d.applications[i]),
                                    ],
                                  ],
                                ),
                              ),
                      ),
                    ],
                  )),
                  _section('إعلانات هتنتهي', child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                    child: FutureBuilder<List<SponsoredAd>>(
                      future: _adsToday,
                      builder: (context, snap) {
                        final now = DateTime.now();
                        final ending = snap.data
                            ?.where((a) =>
                                a.isLiveAt(now) &&
                                !a.endsAt
                                    .isAfter(now.add(const Duration(days: 7))))
                            .toList();
                        return SurfaceCard(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                              if (snap.hasError)
                                Text('مقدرناش نجيب الإعلانات دلوقتي.',
                                    style: AppText.body(t))
                              else if (ending == null)
                                Center(
                                    child: CircularProgressIndicator(
                                        color: t.action))
                              else if (ending.isEmpty)
                                Text('مفيش إعلان شغال هينتهي خلال 7 أيام.',
                                    style: AppText.body(t))
                              else
                                for (final ad in ending)
                                  Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: Text(
                                          '${ad.gymName} · ${ad.headline} · ${fullDate(ad.lastDay)}',
                                          style: AppText.body(t))),
                            ]));
                      },
                    ),
                  )),
                  _section('متابعة الدفع', child: Padding(
                      padding:
                          const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                      child: SurfaceCard(
                          child: Text(
                              'فواتير المقدمين لسه مش متاحة هنا. انتهاء الخطة مش معناه إن فيه فاتورة متأخرة.',
                              style: AppText.body(t))))),
                  _section('عمولة المنصة', child: PlatformCutCard(api: widget.api)),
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
                            icon: GymIcons.bell,
                            value: '${d.pendingCount}',
                            label: 'مقدمين مستنيين',
                            accent: true,
                          ),
                        ),
                        const SizedBox(width: AppSpace.md),
                        Expanded(
                          child: StatTile(
                            icon: GymIcons.person,
                            value: '${d.activeProviders}',
                            label: 'شغالين دلوقتي',
                          ),
                        ),
                        const SizedBox(width: AppSpace.md),
                        Expanded(
                          child: StatTile(
                            icon: GymIcons.clock,
                            value: '${d.expiringCount}',
                            label: 'اشتراكات بتخلص',
                          ),
                        ),
                      ],
                    ),
                  ),
                  // The whole block is the section: the sentence, the list and
                  // the button that adds one, so nothing is left lying open
                  // under a closed header.
                  _section('دعوات مقدمي الخدمة', meta: countLabel(_invites.length, 'دعوات', 'دعوة', 'دعوتين'), child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      0,
                      AppSpace.lg,
                      AppSpace.sm,
                    ),
                    child: Text(
                      'حسابات إنت عملتها وبعتلها دعوة. الحساب هو الإيميل.',
                      style: AppText.meta(t, size: 13),
                    ),
                  ),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                    child: Column(
                      children: <Widget>[
                        if (_invites.isEmpty)
                          SurfaceCard(
                            child: Text(
                              'لسه ما عزمتش حد. اعزم مقدم خدمة بإيميله، '
                              'وهيدخل بحسابه على طول.',
                              style: AppText.caption(t, size: 13),
                            ),
                          )
                        else
                          SurfaceCard(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Column(
                              children: <Widget>[
                                for (int i = 0;
                                    i < _invites.length;
                                    i++) ...<Widget>[
                                  if (i > 0)
                                    Divider(height: 1, color: t.border),
                                  _inviteRow(t, _invites[i]),
                                ],
                              ],
                            ),
                          ),
                        const SizedBox(height: AppSpace.md),
                        AppButton(
                          label: 'اعزم مقدم خدمة',
                          tone: AppButtonTone.outline,
                          onPressed: _invite,
                        ),
                      ],
                    ),
                  ),
                    ],
                  )),
                  // Four entries, one per role. Each opens its own list: the
                  // owner asked to tap a category, not to scroll past three
                  // sections to reach the one he wants.
                  // The platform's revenue, and the door he needs to take a
                  // pound: who paid, and for which branch.
                  _section('اشتراكات المقدمين', child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.lg),
                    child: AppButton(
                      label: 'اشتراكات المقدمين',
                      tone: AppButtonTone.outline,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              PlatformSubscriptionsScreen(api: widget.api),
                        ),
                      ),
                    ),
                  )),
                  _section('الصلاحيات', child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                    child: GrantsPreviewPanel(dashboard: d, api: widget.api),
                  )),
                  _section('المقدمين', meta: countLabel(d.providers.length, 'مقدمين', 'مقدم', 'مقدمين'), child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                    child: SurfaceCard(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: <Widget>[
                          for (int i = 0;
                              i < ProviderKind.values.length;
                              i++) ...<Widget>[
                            if (i > 0) Divider(height: 1, color: t.border),
                            _categoryRow(t, d, ProviderKind.values[i]),
                          ],
                        ],
                      ),
                    ),
                  )),
                  _section('الترويج في الرئيسية', meta: countLabel(d.promoted.length, 'مروجين', 'مروج', 'مروجين'), child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      0,
                      AppSpace.lg,
                      AppSpace.xxl,
                    ),
                    child: SurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'المكان المروّج في أول الرئيسية بتاعت العضو. إنت اللي بتختار مين يقعد فيه، مش المقدم.',
                            style: AppText.caption(t, size: 13),
                          ),
                          const SizedBox(height: AppSpace.sm),
                          for (final PromotedEntry e in d.promoted)
                            _promotedRow(t, e),
                        ],
                      ),
                    ),
                  )),
                  _section('بث لمجموعة', child: BroadcastComposerCard(api: widget.api)),
                  _section('تحويل النجوم', child: RedemptionReviewCard(api: widget.api)),
                  _section('التقييمات', child: RatingsReviewCard(api: widget.api)),
                  _section('الكتالوج', child: PlatformSeedCard(api: widget.api)),
                  _section('الإعلانات الممولة', child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      0,
                      AppSpace.lg,
                      AppSpace.xxl,
                    ),
                    child: SurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'إنت اللي بتكتب الإعلان، مش الجيم. الكتابة بتنشره على '
                            'الرئيسية 30 يوم، وتقدر تقفله قبل ميعاده.',
                            style: AppText.caption(t, size: 13),
                          ),
                          const SizedBox(height: AppSpace.md),
                          AppButton(
                            label: 'اكتب إعلان',
                            tone: AppButtonTone.outline,
                            height: 42,
                            onPressed: () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (BuildContext _) =>
                                      GymAdComposerScreen(api: widget.api),
                                ),
                              );
                              if (mounted) {
                                setState(() {
                                  _ads = widget.api.allAds();
                                });
                              }
                            },
                          ),
                          const SizedBox(height: AppSpace.md),
                          FutureBuilder<List<SponsoredAd>>(
                            future: _ads,
                            builder: (
                              BuildContext context,
                              AsyncSnapshot<List<SponsoredAd>> snap,
                            ) {
                              final List<SponsoredAd>? ads = snap.data;
                              if (ads == null) {
                                return const SizedBox(height: 40);
                              }
                              if (ads.isEmpty) {
                                return Text(
                                  'مفيش إعلانات لسه.',
                                  style: AppText.caption(t, size: 13),
                                );
                              }
                              return Column(
                                children: <Widget>[
                                  for (final SponsoredAd a in ads) _adRow(t, a),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  )),
                ],
              ),
      ),
    );
  }

  /// What the panel shows before it has numbers: the spinner while it is
  /// still waiting, and a card with one sentence and a retry when it is not
  /// going to get them.
  Widget _waiting(AppTokens t) {
    final String? error = _error;
    if (error == null) {
      return Center(child: CircularProgressIndicator(color: t.action));
    }
    return ListView(
      padding: EdgeInsets.zero,
      children: <Widget>[
        const ScreenHeader(title: 'لوحة الإدارة', subtitle: 'المنصة'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
          child: SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(error, style: AppText.body(t)),
                const SizedBox(height: AppSpace.md),
                AppButton(
                  label: 'حاول تاني',
                  tone: AppButtonTone.outline,
                  height: 40,
                  onPressed: () {
                    setState(() => _error = null);
                    _load();
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// One titled block on this screen. The title is a button and the block
  /// starts closed, per the owner's rule for stacked screens: the count stays
  /// on the header so he can see there is something inside without opening it.
  Widget _section(
    String title, {
    String? meta,
    required Widget child,
    bool open = false,
  }) =>
      CollapsibleSection(
        title: title,
        meta: meta,
        initiallyOpen: open,
        child: child,
      );

  Widget _inviteRow(AppTokens t, ProviderInvite i) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.md,
        vertical: AppSpace.sm,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(i.name, style: AppText.label(t, size: 13.5)),
                    const SizedBox(width: 6),
                    Text(i.kind.label, style: AppText.meta(t, size: 13)),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  i.placement.isEmpty ? i.email : '${i.email} · ${i.placement}',
                  style: AppText.meta(t, size: 13),
                ),
              ],
            ),
          ),
          Tag(
            label: i.status.label,
            tone: i.status == InviteStatus.accepted
                ? TagTone.action
                : TagTone.neutral,
          ),
        ],
      ),
    );
  }

  Widget _applicationRow(AppTokens t, ProviderApplication a) {
    return InkWell(
      onTap: () async {
        final bool? changed = await Navigator.of(context).push<bool>(
          MaterialPageRoute<bool>(
            builder: (BuildContext _) =>
                ProviderReviewScreen(api: widget.api, application: a),
          ),
        );
        if (changed == true) {
          await _load();
        }
      },
      child: Padding(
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
                color: t.surfaceAlt,
                shape: BoxShape.circle,
              ),
              child: GymIcon(
                a.kind == ProviderKind.gym
                    ? GymIcons.pin
                    : (a.kind == ProviderKind.coach
                        ? GymIcons.dumbbell
                        : GymIcons.nutrition),
                size: 15,
                color: t.textMuted,
              ),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(a.name, style: AppText.label(t, size: 13.5)),
                  Text(
                    '${a.kind.label} · ${a.area} · ${a.submitted}',
                    style: AppText.meta(t, size: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            const Tag(label: 'مستني', tone: TagTone.neutral),
            const SizedBox(width: AppSpace.sm),
            GymIcon(GymIcons.chevron, size: 13, color: t.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _providerRow(AppTokens t, ManagedProvider p) {
    final String left = p.daysLeft >= 0
        ? 'باقي ${countLabel(p.daysLeft, 'أيام', 'يوم', 'يومين')}'
        : 'خلص من ${countLabel(p.daysLeft.abs(), 'أيام', 'يوم', 'يومين')}';
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext _) => ProviderDetailScreen(
            api: widget.api,
            providerId: p.id,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.md,
          vertical: AppSpace.xs,
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(p.name, style: AppText.label(t, size: 13.5)),
                  Text(
                    '${p.kind.label} · ${p.subscription} · $left',
                    style: AppText.meta(t, size: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Tag(
              label: p.active ? 'شغال' : 'موقوف',
              tone: p.active ? TagTone.action : TagTone.neutral,
            ),
            const SizedBox(width: AppSpace.sm),
            AppButton(
              label: p.active ? 'إيقاف' : 'تشغيل',
              tone: AppButtonTone.outline,
              height: 32,
              expand: false,
              arrow: false,
              onPressed: () => _apply(
                () => widget.api.setProviderSuspended(
                  providerId: p.id,
                  suspended: p.active,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// One role's entry: how many providers it holds, and the way in.
  Widget _categoryRow(AppTokens t, AdminDashboard d, ProviderKind kind) {
    final int count =
        d.providers.where((ManagedProvider p) => p.kind == kind).length;
    return InkWell(
      key: Key('admin-role-${kind.name}'),
      onTap: () async {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (BuildContext _) =>
                ProviderListScreen(api: widget.api, kind: kind),
          ),
        );
        if (mounted) _apply(() async => widget.api.adminDashboard());
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.md, vertical: AppSpace.xs),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(kindTitle(kind), style: AppText.label(t, size: 13.5)),
            ),
            Tag(
              label: countLabel(count, 'مقدمين', 'مقدم', 'مقدمين'),
              tone: TagTone.neutral,
            ),
            const SizedBox(width: AppSpace.sm),
            GymIcon(GymIcons.chevron, size: 13, color: t.textMuted),
          ],
        ),
      ),
    );
  }

  String _kindTitle(ProviderKind kind) {
    switch (kind) {
      case ProviderKind.gym:
        return 'الجيمات';
      case ProviderKind.coach:
        return 'المدربين';
      case ProviderKind.nutritionist:
        return 'التغذية';
      case ProviderKind.supplements:
        return 'المكملات';
    }
  }

  /// One ad in the admin's list: what it says, the period the platform sold,
  /// and the one control that fits its state - switch it on for thirty days,
  /// or stop it now.
  Widget _adRow(AppTokens t, SponsoredAd a) {
    final bool live = adIsLive(a);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${a.gymName} · ${a.headline}',
                  style: AppText.body(t, size: 13).copyWith(
                    fontWeight: live ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
              Tag(
                label:
                    // The pill says what the row is now, not what happened to
                    // it: «متوقف» for an ad the platform stopped, «مستني
                    // التشغيل» for one that was saved and never switched on.
                    live ? 'شغال' : (a.endedEarly ? 'متوقف' : 'مستني التشغيل'),
                tone: live
                    ? TagTone.action
                    : (a.endedEarly ? TagTone.neutral : TagTone.accent),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '${adTargetLabel(a.target)} · لحد ${fullDate(a.lastDay)}',
            style: AppText.caption(t, size: 13),
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              AppButton(
                label: live ? 'اقفله دلوقتي' : 'شغّله 30 يوم',
                tone: live ? AppButtonTone.destructive : AppButtonTone.outline,
                height: 32,
                expand: false,
                arrow: false,
                onPressed: () => _applyAd(
                  () => live
                      ? widget.api.endAd(a.id)
                      : widget.api.activateAd(adId: a.id),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _promotedRow(AppTokens t, PromotedEntry e) {
    return InkWell(
      onTap: () => _apply(
        () => widget.api.setPromoted(
          entryId: e.id,
          promoted: !e.promoted,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: <Widget>[
            GymIcon(
              GymIcons.star,
              size: 16,
              color: e.promoted ? t.accent : t.textMuted,
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Text(
                '${e.name} · ${e.kind.label}',
                style: AppText.body(t, size: 13).copyWith(
                  fontWeight: e.promoted ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
            Tag(
              label: e.promoted ? 'مروّج' : 'عادي',
              tone: e.promoted ? TagTone.action : TagTone.neutral,
            ),
          ],
        ),
      ),
    );
  }
}

/// Creating a provider account: who, what kind, and where they sit. The email
/// is the account, so the invite is the whole of the setup.
class ProviderInviteSheet extends StatefulWidget {
  const ProviderInviteSheet({super.key, required this.api});

  final ApiClient api;

  @override
  State<ProviderInviteSheet> createState() => _ProviderInviteSheetState();
}

class _ProviderInviteSheetState extends State<ProviderInviteSheet> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _placement = TextEditingController();

  /// Nothing is pre-selected: the type decides where the account lands, so it
  /// is picked, not assumed.
  ProviderKind? _kind;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _placement.dispose();
    super.dispose();
  }

  String get _placementLabel {
    switch (_kind ?? ProviderKind.gym) {
      case ProviderKind.gym:
        return 'الفرع';
      case ProviderKind.coach:
        return 'الفرع اللي بيدرّب فيه';
      case ProviderKind.nutritionist:
        return 'الباقة اللي بتشتغل عليها';
      case ProviderKind.supplements:
        return 'مكان التوريد';
    }
  }

  Future<void> _send() async {
    final String email = _email.text.trim();
    if (!email.contains('@') || !email.contains('.')) {
      setState(() => _error = 'اكتب إيميل صحيح، هو اللي بيدخل بيه.');
      return;
    }
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'اكتب اسم المقدم.');
      return;
    }
    final String digits = _phone.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 10 || digits.length > 13) {
      setState(() => _error = 'رقم الموبايل إجباري للمقدم، واكتبه صح.');
      return;
    }
    if (_kind == null) {
      setState(() => _error = 'اختار نوع المقدم: جيم ولا مدرب ولا أخصائي.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final ProviderInvite made = await widget.api.inviteProvider(
      name: _name.text,
      email: email,
      phone: digits,
      kind: _kind!,
      placement: _placement.text,
    );
    if (mounted) {
      Navigator.of(context).pop(made);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: t.background,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadius.card),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(
          AppSpace.lg,
          AppSpace.md,
          AppSpace.lg,
          AppSpace.lg,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('اعزم مقدم خدمة', style: AppText.h2(t, size: 17)),
              const SizedBox(height: 4),
              Text(
                'الإيميل هو الحساب: بيدخل بيه ويوصل لوحته لوحده، مش تطبيق '
                'العضو.',
                style: AppText.meta(t, size: 13),
              ),
              const SizedBox(height: AppSpace.md),
              AppTextField(
                controller: _name,
                label: 'الاسم',
                hint: 'مثال: كابتن أحمد فتحي',
              ),
              const SizedBox(height: AppSpace.md),
              AppTextField(
                controller: _email,
                label: 'الإيميل',
                hint: 'name@example.com',
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: AppSpace.md),
              // A provider registers a number as well as an address: it is how
              // the platform reaches them when a dashboard is not enough.
              AppTextField(
                controller: _phone,
                label: 'رقم الموبايل',
                hint: '01012345678',
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: AppSpace.md),
              Text('النوع', style: AppText.caption(t, size: 13)),
              const SizedBox(height: 6),
              Wrap(
                spacing: AppSpace.sm,
                runSpacing: AppSpace.sm,
                children: <Widget>[
                  for (final ProviderKind k in ProviderKind.values)
                    _kindChip(t, k),
                ],
              ),
              const SizedBox(height: AppSpace.md),
              AppTextField(
                controller: _placement,
                label: _placementLabel,
                hint: _kind == ProviderKind.nutritionist
                    ? 'مثال: باقة 4 حصص'
                    : 'مثال: الزمالك',
              ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: AppSpace.sm),
                Text(
                  _error!,
                  style: TextStyle(color: t.danger, fontSize: 12.5),
                ),
              ],
              const SizedBox(height: AppSpace.md),
              AppButton(
                label: 'ابعت الدعوة',
                busy: _sending,
                onPressed: _sending ? null : _send,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kindChip(AppTokens t, ProviderKind k) {
    final bool selected = k == _kind;
    return Material(
      color: selected ? t.action : Colors.transparent,
      shape: StadiumBorder(
        side: BorderSide(color: selected ? t.action : t.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => setState(() => _kind = k),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.lg,
            vertical: 9,
          ),
          child: Text(
            k.label,
            // 13.5 and medium: at 12.5 the two dots under the ي in "جيم"
            // closed up into one and the chip read "جم".
            style: AppText.label(t, size: 13.5).copyWith(
              color: selected ? Colors.white : t.text,
              fontWeight: FontWeight.w500,
              height: 1.45,
            ),
          ),
        ),
      ),
    );
  }
}
