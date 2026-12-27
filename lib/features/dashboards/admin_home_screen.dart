import 'package:flutter/material.dart';

import '../../data/ads/ads_admin_store.dart';
import '../../data/applications/applications_store.dart';
import '../../data/api_client.dart';
import '../../models/admin_dashboard.dart';
import '../../models/platform_settings.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../widgets/awaiting_panel.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import 'admin_dashboard_screen.dart';
import 'platform_fee_settings_screen.dart';
import 'admin_ads_screen.dart';
import 'provider_list_screen.dart';
import 'provider_review_screen.dart';

/// The admin's front door: the numbers for today, what is waiting on him, and
/// one door per section instead of every section stacked on one page.
///
/// Each door opens the screen that already owns that work. Nothing is rebuilt
/// here; the sections move out of the old pile one at a time, and until the
/// last one moves the pile is still reachable from the bottom of this page.
class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  AdminDashboard? _data;
  PlatformSettings? _settings;
  int _unlocated = 0;

  /// Why the numbers are not here. A failure and a slow answer look the same
  /// while the data is null, so the screen ends on a sentence instead of
  /// spinning for ever.
  String? _error;

  static const Duration _patience = Duration(seconds: 20);

  @override
  void initState() {
    super.initState();
    _load();
  }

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
    final AdminDashboard data = await widget.api.adminDashboard().timeout(_patience);
    final PlatformSettings settings =
        await widget.api.platformSettings().timeout(_patience);
    // A gym with no saved location cannot be found by the nearby list, so it
    // is a thing waiting on him rather than a detail buried in the gym's page.
    int unlocated = 0;
    for (final ManagedProvider p in data.providers) {
      if (p.kind != ProviderKind.gym) {
        continue;
      }
      final ({double lat, double lng})? pin =
          await widget.api.providerLocation(p.id);
      if (pin == null) {
        unlocated++;
      }
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _data = data;
      _settings = settings;
      _unlocated = unlocated;
      _error = null;
    });
  }

  void _open(Widget screen) {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (BuildContext _) => screen))
        .then((_) => _load());
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final AdminDashboard? d = _data;
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            const ScreenHeader(
              title: 'لوحة المنصة',
              subtitle: 'صاحب المنصة هو اللي بيدير من هنا',
            ),
            if (d == null)
              Padding(
                padding: const EdgeInsets.all(24),
                child: AwaitingPanel(error: _error, onRetry: _load),
              )
            else ...<Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg, AppSpace.sm, AppSpace.lg, 0),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: _stat(t, '${_countOf(d, ProviderKind.gym)}',
                          'جيمات', const Key('admin-stat-gyms')),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: _stat(t, '${_countOf(d, ProviderKind.coach)}',
                          'مدربين', const Key('admin-stat-coaches')),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: _stat(t, '${d.applications.length}',
                          'طلبات', const Key('admin-stat-requests')),
                    ),
                  ],
                ),
              ),
              const SectionHeader(title: 'محتاج انتباهك'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                child: SurfaceCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: <Widget>[
                      _attentionRow(
                        t,
                        key: const Key('admin-attention-expiring'),
                        icon: GymIcons.clock,
                        label: 'اشتراكات بتخلص في 7 أيام',
                        count: _expiringWithinSeven(d),
                        onTap: () => _open(
                            ProviderListScreen(api: widget.api, kind: ProviderKind.gym)),
                      ),
                      Divider(height: 1, color: t.border),
                      _attentionRow(
                        t,
                        key: const Key('admin-attention-requests'),
                        icon: GymIcons.person,
                        label: 'طلبات انضمام مستنية',
                        count: d.applications.length,
                        onTap: () => _open(JoinRequestsScreen(api: widget.api)),
                      ),
                      Divider(height: 1, color: t.border),
                      _attentionRow(
                        t,
                        key: const Key('admin-attention-unlocated'),
                        icon: GymIcons.pin,
                        label: 'جيمات من غير مكان محفوظ',
                        count: _unlocated,
                        onTap: () => _open(
                            ProviderListScreen(api: widget.api, kind: ProviderKind.gym)),
                      ),
                    ],
                  ),
                ),
              ),
              const SectionHeader(title: 'الأقسام'),
              _section(t, const Key('admin-open-requests'), 'طلبات الانضمام',
                  '${d.applications.length}', GymIcons.person,
                  () => _open(JoinRequestsScreen(api: widget.api))),
              _section(t, const Key('admin-open-gyms'), 'الجيمات',
                  '${_countOf(d, ProviderKind.gym)}', GymIcons.home,
                  () => _open(
                      ProviderListScreen(api: widget.api, kind: ProviderKind.gym))),
              _section(t, const Key('admin-open-coaches'), 'المدربين',
                  '${_countOf(d, ProviderKind.coach)}', GymIcons.dumbbell,
                  () => _open(ProviderListScreen(
                      api: widget.api, kind: ProviderKind.coach))),
              _section(t, const Key('admin-open-nutrition'), 'أخصائيو التغذية',
                  '${_countOf(d, ProviderKind.nutritionist)}', GymIcons.nutrition,
                  () => _open(ProviderListScreen(
                      api: widget.api, kind: ProviderKind.nutritionist))),
              _section(t, const Key('admin-open-supplements'), 'المكملات',
                  '${_countOf(d, ProviderKind.supplements)}', GymIcons.ticket,
                  () => _open(ProviderListScreen(
                      api: widget.api, kind: ProviderKind.supplements))),
              _section(
                  t,
                  const Key('admin-open-ads'),
                  'الإعلانات',
                  'أول ونص وآخر الصفحة وبوب أب',
                  GymIcons.ticket,
                  () => _open(AdminAdsScreen(
                      store: AdsAdminStore.forApp(), api: widget.api))),
              _section(
                  t,
                  const Key('admin-open-settings'),
                  'الإعدادات',
                  _settings == null
                      ? ''
                      : (_settings!.freeOpenEnded
                          ? 'فترة مجانية مفتوحة'
                          : '${_settings!.freeDays} يوم مجاني'),
                  GymIcons.settings,
                  () => _open(PlatformFeeSettingsScreen(api: widget.api))),
              const SizedBox(height: AppSpace.md),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                child: SurfaceCard(
                  key: const Key('admin-open-all'),
                  onTap: () => _open(AdminDashboardScreen(api: widget.api)),
                  child: Row(
                    children: <Widget>[
                      GymIcon(GymIcons.chart, size: 18, color: t.textMuted),
                      const SizedBox(width: AppSpace.md),
                      Expanded(
                        child: Text(
                          'باقي الأقسام',
                          style: AppText.label(t, size: 13.5),
                        ),
                      ),
                      Flexible(
                        child: Text('الإعلانات، النقاط، الترويج',
                            style: AppText.meta(t, size: 13),
                            textAlign: TextAlign.end,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis),
                      ),
                      const SizedBox(width: 6),
                      GymIcon(GymIcons.chevron,
                          size: 14, color: t.textFaint),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.xl),
            ],
          ],
        ),
      ),
    );
  }

  static int _countOf(AdminDashboard d, ProviderKind kind) =>
      d.providers.where((ManagedProvider p) => p.kind == kind).length;

  /// Seven days is the warning line the owner asked for: a subscription that
  /// runs out inside a week is one he has to call about.
  static int _expiringWithinSeven(AdminDashboard d) => d.providers
      .where((ManagedProvider p) => p.active && p.daysLeft >= 0 && p.daysLeft <= 7)
      .length;

  Widget _stat(AppTokens t, String value, String label, Key key) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: AppRadius.cardAll,
        border: Border.all(color: t.border),
      ),
      child: Column(
        children: <Widget>[
          Text(value, style: AppText.h2(t, size: 20)),
          const SizedBox(height: 2),
          Text(label, style: AppText.meta(t, size: 13)),
        ],
      ),
    );
  }

  Widget _attentionRow(
    AppTokens t, {
    required Key key,
    required GymIconData icon,
    required String label,
    required int count,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.md, vertical: AppSpace.sm),
        child: Row(
          children: <Widget>[
            GymIcon(icon, size: 17, color: count > 0 ? t.accent : t.textMuted),
            const SizedBox(width: AppSpace.md),
            Expanded(child: Text(label, style: AppText.label(t, size: 13))),
            Text(
              count == 0 ? 'ولا حاجة' : '$count',
              style: AppText.meta(t, size: 13).copyWith(
                color: count > 0 ? t.accent : t.textMuted,
              ),
            ),
            const SizedBox(width: 6),
            GymIcon(GymIcons.chevron, size: 13, color: t.textFaint),
          ],
        ),
      ),
    );
  }

  Widget _section(AppTokens t, Key key, String label, String meta, GymIconData icon,
      VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
      child: SurfaceCard(
        key: key,
        onTap: onTap,
        child: Row(
          children: <Widget>[
            GymIcon(icon, size: 18, color: t.action),
            const SizedBox(width: AppSpace.md),
            Expanded(child: Text(label, style: AppText.label(t, size: 13.5))),
            // The meta can be a sentence ("أول ونص وآخر الصفحة وبوب أب"), so it
            // takes the room it needs up to two lines instead of pushing the
            // row past the card's edge.
            if (meta.isNotEmpty)
              Flexible(
                child: Text(
                  meta,
                  style: AppText.meta(t, size: 13),
                  textAlign: TextAlign.end,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            const SizedBox(width: 6),
            GymIcon(GymIcons.chevron, size: 14, color: t.textFaint),
          ],
        ),
      ),
    );
  }
}

/// The review queue: every application waiting, oldest first, each opening the
/// screen that already reviews it.
class JoinRequestsScreen extends StatefulWidget {
  const JoinRequestsScreen({super.key, required this.api, this.store});

  final ApiClient api;

  /// Handed in by a test; in the app it is null and the store comes from the
  /// data layer, which is Firestore once Firebase is up.
  final ApplicationsStore? store;

  @override
  State<JoinRequestsScreen> createState() => _JoinRequestsScreenState();
}

class _JoinRequestsScreenState extends State<JoinRequestsScreen> {
  late Future<AdminDashboard> _data = widget.api.adminDashboard();
  late final ApplicationsStore _store =
      widget.store ?? ApplicationsStore.forApp(widget.api);

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    // The queue is the store's list, not a snapshot taken once: an application
    // that arrives while he is looking at it appears without a refresh.
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: StreamBuilder<List<ProviderApplication>>(
          stream: _store.watchPending(),
          builder: (BuildContext context,
              AsyncSnapshot<List<ProviderApplication>> snap) {
            final List<ProviderApplication>? rows = snap.data;
            return ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                const ScreenHeader(
                  title: 'طلبات الانضمام',
                  subtitle: 'مدربين وأخصائيين وجيمات وشركات مستنيين موافقتك',
                ),
                if (rows == null)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: AwaitingPanel(
                      error: snap.hasError ? loadSentence(snap.error!) : null,
                      onRetry: () => setState(() {}),
                    ),
                  )
                else if (rows.isEmpty)
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                    child: SurfaceCard(
                      child: Text('مفيش طلبات مستنية.',
                          key: const Key('join-requests-empty'),
                          style: AppText.body(t)),
                    ),
                  )
                else
                  for (final ProviderApplication a in rows)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                          AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
                      child: SurfaceCard(
                        key: Key('join-request-${a.id}'),
                        onTap: () => Navigator.of(context)
                            .push(MaterialPageRoute<void>(
                              builder: (BuildContext _) => ProviderReviewScreen(
                                api: widget.api,
                                application: a,
                                store: _store,
                              ),
                            ))
                            .then((_) => setState(() {
                                  _data = widget.api.adminDashboard();
                                })),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(a.name,
                                      style: AppText.label(t, size: 13.5)),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${a.kind.label} · ${a.area} · ${a.submitted}',
                                    style: AppText.meta(t, size: 13),
                                  ),
                                ],
                              ),
                            ),
                            GymIcon(GymIcons.chevron,
                                size: 14, color: t.textFaint),
                          ],
                        ),
                      ),
                    ),
                const SizedBox(height: AppSpace.xl),
              ],
            );
          },
        ),
      ),
    );
  }
}
