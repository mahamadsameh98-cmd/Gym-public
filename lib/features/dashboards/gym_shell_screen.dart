import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/gym_dash_tab.dart';
import '../../models/gym_entry.dart';
import '../../models/chat.dart';
import '../../data/ledger/member_ledger_repository.dart';
import '../../data/ledger/membership_requests_repository.dart';
import '../../data/ledger/provider_links_repository.dart';
import '../../models/provider_dashboard.dart';
import '../../widgets/app_button.dart';
import '../../data/providers/provider_pages_repository.dart';
import 'gym_members_screen.dart';
import 'gym_page_editor_screen.dart';
import 'scan_member_screen.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/surface_card.dart';
import '../gym_profile/gym_profile_screen.dart';

/// The gym's dashboard, in the shape he pointed at: a top bar with the account
/// line and small pill buttons, a row of pill tabs where the active one is
/// filled, then stat cards and the sections underneath.
///
/// Which tabs exist is the platform's setting for that gym, never the gym's
/// own: this screen reads [GymDashTabSettings] and draws what it is given. The tabs
/// that have nothing behind them yet say so instead of showing a fake figure.
class GymShellScreen extends StatefulWidget {
  const GymShellScreen({
    super.key,
    required this.api,
    required this.gymId,
    this.initialTab = GymDashTab.home,
  });

  final ApiClient api;
  final String gymId;

  /// The tab it opens on. Home for the gym; a preview or a test can ask for
  /// another one.
  final GymDashTab initialTab;

  @override
  State<GymShellScreen> createState() => _GymShellScreenState();
}

class _GymShellScreenState extends State<GymShellScreen> {
  late Future<ProviderDashboard> _dash =
      widget.api.providerDashboard(widget.gymId);
  late Future<GymDashTabSettings> _tabs = widget.api.gymTabs(widget.gymId);
  late Future<List<GymEntry>> _entries = widget.api.gymEntries(widget.gymId);
  late GymDashTab _tab = widget.initialTab;

  void _reload() {
    setState(() {
      _dash = widget.api.providerDashboard(widget.gymId);
      _tabs = widget.api.gymTabs(widget.gymId);
      _entries = widget.api.gymEntries(widget.gymId);
    });
  }

  Future<void> _openMyPage() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => GymProfileScreen(
          api: widget.api,
          gymId: widget.gymId,
          viewerProviderId: widget.gymId,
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
        child: FutureBuilder<List<Object?>>(
          future: Future.wait<Object?>(
              <Future<Object?>>[_dash, _tabs, _entries]),
          builder: (BuildContext context, AsyncSnapshot<List<Object?>> snap) {
            final ProviderDashboard? d =
                snap.data?[0] as ProviderDashboard?;
            final GymDashTabSettings tabs =
                (snap.data?[1] as GymDashTabSettings?) ?? GymDashTabSettings.all;
            final List<GymEntry> entries =
                (snap.data?[2] as List<GymEntry>?) ?? const <GymEntry>[];
            final List<GymDashTab> row = GymDashTab.order
                .where((GymDashTab g) => tabs.shows(g))
                .toList();
            final GymDashTab active = row.contains(_tab)
                ? _tab
                : (row.isEmpty ? GymDashTab.home : row.first);
            return Column(
              children: <Widget>[
                _TopBar(
                  name: d?.providerName ?? '',
                  tokens: t,
                  onMyPage: _openMyPage,
                  onRefresh: _reload,
                ),
                _TabRow(
                  tabs: row,
                  active: active,
                  tokens: t,
                  onPick: (GymDashTab picked) => setState(() => _tab = picked),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      AppSpace.sm,
                      AppSpace.lg,
                      AppSpace.lg,
                    ),
                    children: _body(active, d, entries, t),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _body(
    GymDashTab tab,
    ProviderDashboard? d,
    List<GymEntry> entries,
    AppTokens t,
  ) {
    switch (tab) {
      case GymDashTab.home:
        return <Widget>[
          _StatGrid(d: d, entries: entries, tokens: t),
          const SizedBox(height: AppSpace.md),
          // His own page first: a gym that cannot change its name or its line
          // is not really on the platform.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
            child: AppButton(
              key: const Key('gym-page-door'),
              label: 'صفحة الجيم',
              tone: AppButtonTone.outline,
              arrow: false,
              onPressed: () {
                final ProviderPagesRepository? pages =
                    ProviderPagesRepository.tryForApp();
                if (pages == null) {
                  return;
                }
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (BuildContext _) => GymPageEditorScreen(
                      gymId: widget.gymId,
                      pages: pages,
                      api: widget.api,
                      initialName: d?.providerName ?? '',
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          // The scan, where the gym starts its day: a member at the desk is
          // the one thing this dashboard exists to handle.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
            child: AppButton(
              key: const Key('gym-scan-member'),
              label: 'امسح كود العضو',
              arrow: false,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (BuildContext _) => ScanMemberScreen(
                    providerId: widget.gymId,
                    providerName: d?.providerName ?? '',
                    links: ProviderLinksRepository(),
                    ledger: MemberLedgerRepository(),
                    plans: () => widget.api.planOffers(widget.gymId),
                    // The branch the platform activates. Reading it here is what
                    // makes the activation mean something on the gym's side.
                    branchActivatedUntil: ProviderPagesRepository.tryForApp() == null
                        ? null
                        : ProviderPagesRepository.tryForApp()!
                            .activation(widget.gymId, 'main'),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          // Who is a member here, and who came in. The scan creates the first
          // of those; this is where the gym sees it.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
            child: AppButton(
              key: const Key('gym-members-door'),
              label: 'أعضاء الجيم والدخول',
              tone: AppButtonTone.outline,
              arrow: false,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (BuildContext _) => GymMembersScreen(
                    gymId: widget.gymId,
                    ledger: MemberLedgerRepository(),
                    // The requests members send from their own phones, and the
                    // plans this gym sells, so the gym can answer with its own
                    // price instead of the app inventing one.
                    requests: MembershipRequestsRepository.tryForApp(),
                    plans: () => widget.api.planOffers(widget.gymId),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.md),
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('سجل الدخول', style: AppText.title(t, size: 15)),
                const SizedBox(height: 6),
                if (entries.isEmpty) ...<Widget>[
                  Text(
                    'لسه مفيش تسجيل دخول النهاردة.',
                    key: const Key('gym-history-empty'),
                    style: AppText.body(t, size: 12.5),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'كل واحد بيتسجل من تاب السكان، وبعدها هتلاقي هنا مين دخل '
                    'الساعة كام.',
                    style: AppText.caption(t, size: 13),
                  ),
                ] else
                  for (final GymEntry e in entries.take(10))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(e.name,
                                style: AppText.label(t, size: 12.5)),
                          ),
                          Text(
                            '${e.kind.label} · ${_clock(e.at)}',
                            style: AppText.caption(t, size: 13),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ];
      case GymDashTab.profile:
        return <Widget>[
          _Soon(
            title: 'البروفايل',
            body: 'صفحتك اللي الأعضاء بيشوفوها، وكل حاجة فيها بتتعدل من هنا.',
            actionLabel: 'افتح صفحتي',
            onAction: _openMyPage,
            tokens: t,
          ),
        ];
      case GymDashTab.clients:
        return <Widget>[
          _ClientsTab(
            api: widget.api,
            gymId: widget.gymId,
            members: d?.members ?? const <FollowUpMember>[],
            tokens: t,
          ),
        ];
      case GymDashTab.team:
        return <Widget>[
          _Soon(
            title: 'الفريق',
            body: 'الناس اللي عيّنتهم، والتوظيف بإيميل أو كود الحساب.',
            tokens: t,
          ),
        ];
      case GymDashTab.subscriptions:
        return <Widget>[
          _Soon(
            title: 'الاشتراكات',
            body: 'اشتراكات العملاء ومدتها وحالتها.',
            tokens: t,
          ),
        ];
      case GymDashTab.offers:
        return <Widget>[
          _Soon(
            title: 'العروض',
            body: 'العروض الشغالة دلوقتي على الجيم.',
            tokens: t,
          ),
        ];
      case GymDashTab.scan:
        return <Widget>[
          _Soon(
            title: 'سكان',
            body: 'كاميرا الجيم بتقرا كود العضو وتسجّل دخوله، وتفرّق بين عميل '
                'الجيم وعميل مدرب من مدربينك وفرد من فريقك.',
            tokens: t,
          ),
        ];
      case GymDashTab.revenue:
        return <Widget>[
          _Soon(
            title: 'الإيرادات',
            body: 'الفلوس اللي دخلت الجيم، من الاشتراكات والإيرادات التانية.',
            tokens: t,
          ),
        ];
    }
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.name,
    required this.tokens,
    required this.onMyPage,
    required this.onRefresh,
  });

  final String name;
  final AppTokens tokens;
  final VoidCallback onMyPage;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        AppSpace.sm,
        AppSpace.lg,
        AppSpace.sm,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('لوحة الجيم', style: AppText.caption(t, size: 13)),
                Text(
                  name.isEmpty ? '—' : name,
                  key: const Key('gym-shell-name'),
                  style: AppText.h1(t, size: 17),
                ),
              ],
            ),
          ),
          _Pill(
            pillKey: const Key('gym-shell-my-page'),
            label: 'صفحتي',
            onTap: onMyPage,
            tokens: t,
          ),
          const SizedBox(width: 6),
          _Pill(
            pillKey: const Key('gym-shell-refresh'),
            label: 'تحديث',
            onTap: onRefresh,
            tokens: t,
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.pillKey,
    required this.label,
    required this.onTap,
    required this.tokens,
  });

  final Key pillKey;
  final String label;
  final VoidCallback onTap;
  final AppTokens tokens;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = tokens;
    return GestureDetector(
      key: pillKey,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: t.border),
        ),
        child: Text(label, style: AppText.caption(t, size: 13)),
      ),
    );
  }
}

class _TabRow extends StatelessWidget {
  const _TabRow({
    required this.tabs,
    required this.active,
    required this.tokens,
    required this.onPick,
  });

  final List<GymDashTab> tabs;
  final GymDashTab active;
  final AppTokens tokens;
  final ValueChanged<GymDashTab> onPick;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = tokens;
    return SizedBox(
      height: 46,
      child: Stack(
        children: <Widget>[
          ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        itemCount: tabs.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (BuildContext context, int i) {
          final GymDashTab tab = tabs[i];
          final bool on = tab == active;
          return GestureDetector(
            key: Key('gym-tab-${tab.name}'),
            onTap: () => onPick(tab),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? t.action : t.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: on ? t.action : t.border),
              ),
              child: Text(
                tab.label,
                style: AppText.label(t, size: 12.5).copyWith(
                  color: on ? t.onAction : t.textMuted,
                ),
              ),
            ),
          );
        },
          ),
          // The row scrolls: a pill that runs past the edge fades out instead
          // of being cut through the middle of a word.
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 22,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: <Color>[
                      t.background,
                      t.background.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatGrid extends StatelessWidget {
  const _StatGrid({
    required this.d,
    required this.entries,
    required this.tokens,
  });

  final ProviderDashboard? d;
  final List<GymEntry> entries;
  final AppTokens tokens;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = tokens;
    final DateTime today = DateTime.now();
    // The two figures that have a record behind them come from that record:
    // the expiring count is the same seven-day rule the Clients filter uses,
    // and today's entries are the log below the cards, so the number and the
    // list cannot disagree.
    final int expiring = (d?.members ?? const <FollowUpMember>[]).where((m) {
      final int? left = m.daysLeft();
      return left != null && left >= 0 && left <= 7;
    }).length;
    final int insideToday =
        entries.where((GymEntry e) => e.onDay(today)).length;
    final List<(String, String, String)> cards = <(String, String, String)>[
      ('عملاء مشتركين', '${d?.activeClients ?? 0}', 'client'),
      ('داخلين النهاردة', '$insideToday', 'today'),
      ('محتاجين متابعة', '${d?.actionCount ?? 0}', 'follow'),
      ('فاضلهم 7 أيام', '$expiring', 'expiring'),
    ];
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: AppSpace.sm,
      crossAxisSpacing: AppSpace.sm,
      childAspectRatio: 1.9,
      children: <Widget>[
        for (final (String label, String value, String id) in cards)
          Container(
            key: Key('gym-stat-$id'),
            padding: const EdgeInsets.all(AppSpace.md),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: AppRadius.cardAll,
              border: Border.all(color: t.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(label, style: AppText.caption(t, size: 13)),
                Text(value, style: AppText.h1(t, size: 20)),
              ],
            ),
          ),
      ],
    );
  }
}

/// The time on the entry, as a clock face: 6:42 م.
String _clock(DateTime at) {
  final int hour = at.hour % 12 == 0 ? 12 : at.hour % 12;
  final String minute = at.minute.toString().padLeft(2, '0');
  return ltr('$hour:$minute ${at.hour < 12 ? 'ص' : 'م'}');
}

/// A tab whose data is not there yet: it says what it will hold rather than
/// showing invented figures.
class _Soon extends StatelessWidget {
  const _Soon({
    required this.title,
    required this.body,
    required this.tokens,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String body;
  final AppTokens tokens;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = tokens;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: AppText.title(t, size: 15)),
          const SizedBox(height: 6),
          Text(body, style: AppText.body(t, size: 12.5)),
          if (actionLabel != null && onAction != null) ...<Widget>[
            const SizedBox(height: AppSpace.sm),
            GestureDetector(
              key: Key('gym-soon-$title'),
              onTap: onAction,
              child: Text(
                actionLabel!,
                style: AppText.caption(t, size: 13).copyWith(
                  color: t.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            'الشاشة دي لسه بتتبني.',
            style: AppText.caption(t, size: 13),
          ),
        ],
      ),
    );
  }
}

/// The members subscribed with this gym: the list, the filters over it, and the
/// ones whose time is nearly up.
class _ClientsTab extends StatefulWidget {
  const _ClientsTab({
    required this.api,
    required this.gymId,
    required this.members,
    required this.tokens,
  });

  final ApiClient api;
  final String gymId;
  final List<FollowUpMember> members;
  final AppTokens tokens;

  @override
  State<_ClientsTab> createState() => _ClientsTabState();
}

class _ClientsTabState extends State<_ClientsTab> {
  /// Null means "all"; a string is one subscription kind.
  String? _kind;
  bool _expiringOnly = false;
  bool _sending = false;
  int _sent = 0;

  List<FollowUpMember> get _shown {
    return widget.members.where((FollowUpMember m) {
      if (_kind != null && m.subscription != _kind) {
        return false;
      }
      if (_expiringOnly) {
        final int? left = m.daysLeft();
        // The last seven days: today counts, an already-ended one does not.
        if (left == null || left < 0 || left > 7) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  Future<void> _openRecord(FollowUpMember m) async {
    final AppTokens t = widget.tokens;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: t.surface,
      showDragHandle: true,
      builder: (BuildContext sheet) => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.lg,
          0,
          AppSpace.lg,
          AppSpace.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(m.name, style: AppText.h1(t, size: 18)),
            const SizedBox(height: 8),
            _recordRow(t, 'الاشتراك', m.subscription),
            _recordRow(t, 'بدأ', m.since),
            _recordRow(
              t,
              'فاضل',
              switch (m.daysLeft()) {
                final int d when d > 0 => '$d يوم',
                final int d when d == 0 => 'بينتهي النهاردة',
                final int _ => 'خلص',
                _ => '—',
              },
            ),
            if (m.heightCm != null) _recordRow(t, 'الطول', '${m.heightCm} سم'),
            if (m.weightKg != null)
              _recordRow(t, 'الوزن', '${plainFigure(m.weightKg!)} كجم'),
            if (m.phone.isNotEmpty) _recordRow(t, 'الموبايل', ltr(m.phone)),
            const SizedBox(height: AppSpace.md),
            GestureDetector(
              key: Key('client-message-${m.id}'),
              onTap: () => _message(m),
              child: Row(
                children: <Widget>[
                  GymIcon(GymIcons.info, size: 16, color: t.accent),
                  const SizedBox(width: 6),
                  Text(
                    'ابعت رسالة',
                    style: AppText.caption(t, size: 13).copyWith(
                      color: t.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _recordRow(AppTokens t, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: <Widget>[
            Expanded(child: Text(label, style: AppText.caption(t, size: 13))),
            Text(value, style: AppText.label(t, size: 13)),
          ],
        ),
      );

  /// A message goes into the member's thread with the gym, which exists only
  /// when he is subscribed: the list is the permission check.
  Future<bool> _message(FollowUpMember m, {String? body}) async {
    final List<ChatThread> threads = await widget.api.chatThreads();
    ChatThread? thread;
    for (final ChatThread c in threads) {
      if (c.providerId == m.id || c.providerName == m.name) {
        thread = c;
        break;
      }
    }
    if (thread == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('مفيش محادثة بينك وبين ${m.name} على التطبيق.'),
          ),
        );
      }
      return false;
    }
    await widget.api.sendChatMessage(
      threadId: thread.id,
      body: body ?? 'أهلاً ${m.name}، حابين نطمن عليك.',
    );
    return true;
  }

  Future<void> _messageAll(List<FollowUpMember> expiring) async {
    if (_sending) {
      return;
    }
    setState(() {
      _sending = true;
      _sent = 0;
    });
    int sent = 0;
    for (final FollowUpMember m in expiring) {
      try {
        if (await _message(
          m,
          body: 'أهلاً ${m.name}، اشتراكك فاضل ${m.daysLeft()} يوم. '
              'تعالى نجدد قبل ما يخلص.',
        )) {
          sent++;
        }
      } on Exception {
        break;
      }
    }
    if (mounted) {
      setState(() {
        _sending = false;
        _sent = sent;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = widget.tokens;
    final List<FollowUpMember> shown = _shown;
    final List<String> kinds = <String>{
      for (final FollowUpMember m in widget.members) m.subscription,
    }.toList();
    final List<FollowUpMember> expiring = widget.members
        .where((FollowUpMember m) {
          final int? left = m.daysLeft();
          return left != null && left >= 0 && left <= 7;
        })
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: <Widget>[
              _FilterChip(
                chipKey: const Key('clients-filter-all'),
                label: 'الكل',
                on: _kind == null && !_expiringOnly,
                onTap: () => setState(() {
                  _kind = null;
                  _expiringOnly = false;
                }),
                tokens: t,
              ),
              for (final String kind in kinds)
                _FilterChip(
                  chipKey: Key('clients-filter-$kind'),
                  label: kind,
                  on: _kind == kind,
                  onTap: () => setState(() {
                    _kind = kind;
                    _expiringOnly = false;
                  }),
                  tokens: t,
                ),
              _FilterChip(
                chipKey: const Key('clients-filter-expiring'),
                label: 'فاضلهم 7 أيام',
                on: _expiringOnly,
                onTap: () => setState(() {
                  _expiringOnly = true;
                  _kind = null;
                }),
                tokens: t,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        if (_expiringOnly && expiring.isNotEmpty) ...<Widget>[
          GestureDetector(
            key: const Key('clients-message-all'),
            onTap: _sending ? null : () => _messageAll(expiring),
            child: Text(
              _sending
                  ? 'بنبعت…'
                  : 'راسلهم كلهم (${expiring.length})',
              style: AppText.caption(t, size: 13)
                  .copyWith(color: t.accent, fontWeight: FontWeight.w700),
            ),
          ),
          if (_sent > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'اتبعتت لـ $_sent',
                key: const Key('clients-sent'),
                style: AppText.caption(t, size: 13),
              ),
            ),
          const SizedBox(height: AppSpace.sm),
        ],
        if (shown.isEmpty)
          SurfaceCard(
            child: Text(
              'مفيش عميل في الفلتر ده.',
              key: const Key('clients-empty'),
              style: AppText.body(t, size: 12.5),
            ),
          )
        else
          SurfaceCard(
            child: Column(
              children: <Widget>[
                for (final FollowUpMember m in shown)
                  InkWell(
                    key: Key('client-row-${m.id}'),
                    onTap: () => _openRecord(m),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(m.name, style: AppText.label(t, size: 13)),
                                Text(
                                  '${m.subscription} · ${m.since}',
                                  style: AppText.caption(t, size: 13),
                                ),
                              ],
                            ),
                          ),
                          if (m.daysLeft() case final int left)
                            Text(
                              left <= 7
                                  ? 'فاضل $left يوم'
                                  : 'فاضل $left يوم',
                              style: AppText.caption(t, size: 13).copyWith(
                                color: left <= 7 ? t.accent : t.textMuted,
                                fontWeight:
                                    left <= 7 ? FontWeight.w700 : FontWeight.w500,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.chipKey,
    required this.label,
    required this.on,
    required this.onTap,
    required this.tokens,
  });

  final Key chipKey;
  final String label;
  final bool on;
  final VoidCallback onTap;
  final AppTokens tokens;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = tokens;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 6),
      child: GestureDetector(
        key: chipKey,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? t.actionSoft : t.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: on ? t.action : t.border),
          ),
          child: Text(
            label,
            style: AppText.caption(t, size: 13).copyWith(
              color: on ? t.action : t.textMuted,
              fontWeight: on ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
