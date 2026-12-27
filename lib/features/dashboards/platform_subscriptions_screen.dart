import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/providers/provider_pages_repository.dart';
import '../../models/admin_dashboard.dart';
import '../../models/provider_billing.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../util/search_text.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/awaiting_panel.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

/// The platform's revenue: who pays GymReach, and for how long.
///
/// The money does not pass through the app. A provider sends an InstaPay
/// transfer and then sends the owner the reference; the owner finds the account
/// by that code, by the phone it registered, or by its name, and activates it
/// for a number of days. The account's own door follows this record, so
/// activating here is what lets the provider work.
class PlatformSubscriptionsScreen extends StatefulWidget {
  const PlatformSubscriptionsScreen({
    super.key,
    required this.api,
    this.pages,
  });

  final ApiClient api;

  /// The database the real signups come from. Handed in by a test; in the app
  /// it is built from the app's own Firebase.
  final ProviderPagesRepository? pages;

  @override
  State<PlatformSubscriptionsScreen> createState() =>
      _PlatformSubscriptionsScreenState();
}

class _PlatformSubscriptionsScreenState
    extends State<PlatformSubscriptionsScreen> {
  final TextEditingController _search = TextEditingController();
  List<ManagedProvider>? _providers;
  Map<String, ProviderBilling> _billing = <String, ProviderBilling>{};
  String? _error;

  /// Providers who signed up in the app, with the branch the approval created.
  /// The demo record below them is sample data; these are real accounts, and
  /// the screen keeps the two apart rather than blending them.
  List<RealProvider> _real = <RealProvider>[];
  ProviderPagesRepository? _pages;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_error != null && mounted) {
      setState(() => _error = null);
    }
    _pages ??= widget.pages ?? ProviderPagesRepository.tryForApp();
    try {
      final AdminDashboard d = await widget.api.adminDashboard();
      final List<ProviderBilling> billing = await widget.api.providerBilling();
      if (!mounted) {
        return;
      }
      setState(() {
        _providers = d.providers;
        // Keyed by branch when there is one: two branches of the same gym are
        // two records, and collapsing them loses the one that lapsed.
        _billing = <String, ProviderBilling>{
          for (final ProviderBilling b in billing)
            (b.branchId ?? b.providerId): b,
        };
        _error = null;
      });
      final ProviderPagesRepository? pages = _pages;
      if (pages != null) {
        try {
          final List<RealProvider> real = await pages.realProviders();
          if (mounted) {
            setState(() => _real = real);
          }
        } catch (_) {
          // The database being unreachable does not empty the screen: the demo
          // record still paints, and this list simply stays as it was.
        }
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = loadSentence(error));
      }
    }
  }

  /// The record the row speaks for: an active branch if there is one, else the
  /// first. A gym with several branches still has one row, and its row must not
  /// read as unpaid because a second branch was keyed under its own id.
  ProviderBilling _billingFor(ManagedProvider p) {
    final List<ProviderBilling> mine = _recordsFor(p);
    if (mine.isEmpty) {
      return ProviderBilling(providerId: p.id);
    }
    for (final ProviderBilling b in mine) {
      if (b.active) {
        return b;
      }
    }
    return mine.first;
  }

  /// Every record that belongs to this provider: one per branch for a gym, one
  /// for everyone else.
  List<ProviderBilling> _recordsFor(ManagedProvider p) => <ProviderBilling>[
        for (final MapEntry<String, ProviderBilling> e in _billing.entries)
          if (e.value.providerId == p.id) e.value,
      ];

  /// The nearest end date across the provider's branches: the number the row
  /// shows, because the branch that runs out first is the one he has to chase.
  ProviderBilling? _nearest(ManagedProvider p) {
    final List<ProviderBilling> rows = _recordsFor(p)
        .where((ProviderBilling b) => b.activeUntil != null)
        .toList()
      ..sort((ProviderBilling a, ProviderBilling b) =>
          a.activeUntil!.compareTo(b.activeUntil!));
    return rows.isEmpty ? null : rows.first;
  }

  /// The three things a provider can be found by, and the lenient comparison
  /// that makes a name typed from memory land on the account.
  bool _matches(ManagedProvider p, String query) {
    if (query.trim().isEmpty) {
      return true;
    }
    final String digits = digitsOnly(query);
    if (digits.isNotEmpty && digitsOnly(p.phone).contains(digits)) {
      return true;
    }
    return matchesAny(
      query,
      <String?>[
        p.name,
        p.email,
        for (final ProviderBilling b in _recordsFor(p)) b.code,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final List<ManagedProvider>? all = _providers;
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: all == null
            ? AwaitingPanel(error: _error, onRetry: _load)
            : ListView(
                padding: EdgeInsets.zero,
                children: <Widget>[
                  const ScreenHeader(
                    title: 'اشتراكات المقدمين',
                    subtitle: 'اللي بيدفعوا للمنصة',
                  ),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                    child: AppTextField(
                      controller: _search,
                      label: 'دوّر بالكود أو الموبايل أو الاسم',
                      hint: 'مثال: IP-8841-220 أو 01012345678',
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  ..._realBlock(t),
                  for (final ProviderKind kind in ProviderKind.values)
                    ..._kindBlock(t, kind, all),
                  const SizedBox(height: AppSpace.xxl),
                ],
              ),
      ),
    );
  }

  /// The providers who signed up in the app. Their activation is a real write
  /// against a real branch, which is what makes the button mean something.
  List<Widget> _realBlock(AppTokens t) {
    if (_real.isEmpty) {
      return const <Widget>[];
    }
    return <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpace.lg, AppSpace.xl, AppSpace.lg, AppSpace.sm),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text('سجلوا من التطبيق',
                  style: AppText.h2(t, size: 17)),
            ),
            Text('${_real.length} مقدم',
                style: AppText.meta(t, size: 13)),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        child: SurfaceCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: <Widget>[
              for (int i = 0; i < _real.length; i++) ...<Widget>[
                if (i > 0) Divider(height: 1, color: t.border),
                _realRow(t, _real[i]),
              ],
            ],
          ),
        ),
      ),
    ];
  }

  Widget _realRow(AppTokens t, RealProvider p) {
    final RealBranch? branch =
        p.branches.isEmpty ? null : p.branches.first;
    final DateTime? until = branch?.activatedUntil;
    final bool active = until != null && until.isAfter(DateTime.now().toUtc());
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.md, vertical: AppSpace.sm),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(p.displayName, style: AppText.label(t, size: 13.5)),
                const SizedBox(height: 2),
                Text(
                  branch == null
                      ? 'مفيش فرع لسه'
                      : '${branch.name} · ${kindLabel(p.kind)}',
                  style: AppText.meta(t, size: 13),
                ),
                const SizedBox(height: 6),
                // The pill goes under the name rather than beside it: at 360 a
                // date beside a name and a button is the row that overflows.
                Tag(
                  label:
                      active ? 'مفعّل لحد ${fullDate(until.toLocal())}' : 'مفعّلش',
                  tone: active ? TagTone.action : TagTone.neutral,
                ),
              ],
            ),
          ),
          if (branch != null) ...<Widget>[
            const SizedBox(width: AppSpace.sm),
            TextButton(
              key: Key('real-activate-${p.id}-${branch.id}'),
              onPressed: () => _activateReal(p, branch),
              child: Text('شغّل',
                  style: AppText.label(t, size: 13).copyWith(color: t.action)),
            ),
          ],
        ],
      ),
    );
  }

  String kindLabel(String kind) {
    switch (kind) {
      case 'gym':
        return 'جيم';
      case 'coach':
        return 'مدرب';
      case 'nutritionist':
        return 'أخصائي تغذية';
      case 'supplements':
        return 'مكملات';
    }
    return kind;
  }

  Future<void> _activateReal(RealProvider p, RealBranch branch) async {
    final ProviderPagesRepository? pages = _pages;
    if (pages == null) {
      return;
    }
    final int? days = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: TokensScope.of(context).elevated,
      builder: (BuildContext context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final int d in <int>[30, 90, 365])
              ListTile(
                key: Key('real-days-$d'),
                title: Text('$d يوم'),
                onTap: () => Navigator.of(context).pop(d),
              ),
          ],
        ),
      ),
    );
    if (days == null || !mounted) {
      return;
    }
    try {
      await pages.activateBranch(p.id, branch.id, days: days);
      await _load();
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'التفعيل ماسجّلش. جرّب تاني.');
      }
    }
  }

  List<Widget> _kindBlock(
    AppTokens t,
    ProviderKind kind,
    List<ManagedProvider> all,
  ) {
    final List<ManagedProvider> rows = all
        .where((ManagedProvider p) => p.kind == kind)
        .where((ManagedProvider p) => _matches(p, _search.text))
        .toList();
    if (rows.isEmpty) {
      return const <Widget>[];
    }
    final int active = rows
        .where((ManagedProvider p) => _billingFor(p).active)
        .length;
    return <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpace.lg, AppSpace.xl, AppSpace.lg, AppSpace.sm),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(_kindTitle(kind), style: AppText.h2(t, size: 17)),
            ),
            Text(
              '${countLabel(rows.length, 'مقدمين', 'مقدم', 'مقدمين')} · '
              '$active شغال',
              style: AppText.meta(t, size: 13),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        child: SurfaceCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: <Widget>[
              for (int i = 0; i < rows.length; i++) ...<Widget>[
                if (i > 0) Divider(height: 1, color: t.border),
                _row(t, rows[i]),
              ],
            ],
          ),
        ),
      ),
    ];
  }

  Widget _row(AppTokens t, ManagedProvider p) {
    final ProviderBilling? nearest = _nearest(p);
    final int branches = _recordsFor(p).length;
    return InkWell(
      key: Key('billing-${p.id}'),
      onTap: () => _open(p),
      child: Padding(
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
                  Text(p.name, style: AppText.label(t, size: 13.5)),
                  const SizedBox(height: 2),
                  // The code sits on its own line, laid out left to right, so a
                  // Latin code never reorders against the Arabic label or wraps
                  // mid-word in a narrow column.
                  if (branches > 1)
                    Text(
                      '$branches فروع، كل فرع بيتفعّل لوحده',
                      style: AppText.meta(t, size: 13)
                          .copyWith(color: t.text),
                    )
                  else if (nearest?.code.isNotEmpty ?? false) ...<Widget>[
                    Text(
                      'كود الدفع',
                      style: AppText.meta(t, size: 12)
                          .copyWith(color: t.textMuted),
                    ),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        nearest!.code,
                        style: AppText.meta(t, size: 13).copyWith(
                          color: t.text,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ] else
                    Text(
                      'مفيش كود دفع مسجّل',
                      style: AppText.meta(t, size: 13)
                          .copyWith(color: t.textMuted),
                    ),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Tag(
              label: nearest == null
                  ? 'مفعّلش'
                  : (nearest.active
                      ? 'شغال لحد ${fullDate(nearest.activeUntil!)}'
                      : 'خلص ${fullDate(nearest.activeUntil!)}'),
              tone: nearest?.active ?? false
                  ? TagTone.action
                  : TagTone.neutral,
            ),
            const SizedBox(width: AppSpace.sm),
            GymIcon(GymIcons.chevron, size: 13, color: t.textMuted),
          ],
        ),
      ),
    );
  }

  Future<void> _open(ManagedProvider p) async {
    final bool? changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) => _ActivateSheet(
        api: widget.api,
        provider: p,
      ),
    );
    if (changed == true) {
      await _load();
    }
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
        return 'شركات المكملات';
    }
  }
}

/// One provider, his branches, and the action per branch: activate it for a
/// number of days, or close it. Activation is per branch, so a gym that paid
/// for one branch keeps that one open while the other is shut.
class _ActivateSheet extends StatefulWidget {
  const _ActivateSheet({required this.api, required this.provider});

  final ApiClient api;
  final ManagedProvider provider;

  @override
  State<_ActivateSheet> createState() => _ActivateSheetState();
}

class _ActivateSheetState extends State<_ActivateSheet> {
  ProviderDetail? _detail;
  Map<String, ProviderBilling> _billing = <String, ProviderBilling>{};
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final ProviderDetail detail =
          await widget.api.providerDetail(widget.provider.id);
      final List<ProviderBilling> billing = await widget.api.providerBilling();
      if (!mounted) {
        return;
      }
      setState(() {
        _detail = detail;
        _billing = <String, ProviderBilling>{
          for (final ProviderBilling b in billing)
            (b.branchId ?? b.providerId): b,
        };
        _error = null;
      });
    } catch (error) {
      if (mounted) {
        setState(() => _error = loadSentence(error));
      }
    }
  }

  Future<void> _activate(String key, int days, String code) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (code.isNotEmpty) {
        await widget.api.setProviderCode(
            providerId: widget.provider.id, code: code);
      }
      await widget.api.activateProvider(
        providerId: widget.provider.id,
        days: days,
        branchId: key == widget.provider.id ? null : key,
      );
      await _load();
    } catch (error) {
      if (mounted) {
        setState(() => _error = loadSentence(error));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _setOpen(String branchId, bool open) async {
    setState(() => _busy = true);
    try {
      await widget.api.setBranchOpen(
        gymId: widget.provider.id,
        branchId: branchId,
        open: open,
      );
      await _load();
    } catch (error) {
      if (mounted) {
        setState(() => _error = loadSentence(error));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final ManagedProvider p = widget.provider;
    final ProviderDetail? detail = _detail;
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: t.background,
          borderRadius:
              const BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
        ),
        padding: const EdgeInsets.fromLTRB(
            AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.lg),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(p.name, style: AppText.h2(t, size: 17)),
              const SizedBox(height: 2),
              Text(
                '${p.kind.label} · ${p.email.isEmpty ? 'مفيش إيميل' : p.email}'
                ' · ${p.phone.isEmpty ? 'مفيش موبايل' : p.phone}',
                style: AppText.meta(t, size: 13),
              ),
              const SizedBox(height: AppSpace.md),
              if (detail == null)
                AwaitingPanel(error: _error, onRetry: _load)
              else ...<Widget>[
                if (detail.branches.isEmpty)
                  _unit(t, key: p.id, name: p.name, area: '', open: true)
                else
                  for (final BranchStatus b in detail.branches)
                    _unit(
                      t,
                      key: b.id,
                      name: b.name,
                      area: b.area,
                      open: b.open,
                    ),
              ],
              if (_error != null && detail != null) ...<Widget>[
                const SizedBox(height: AppSpace.sm),
                Text(_error!, style: TextStyle(color: t.danger, fontSize: 13)),
              ],
              const SizedBox(height: AppSpace.md),
              Text(
                'الفلوس بتتحوّل بره التطبيق، والكود هو اللي بيربطها بالحساب. '
                'تفعيل فرع بيفتحه على طول، ولو فرع خلص ومتدفعش بيتقفل لوحده '
                'ومش بيظهر للاعبين.',
                style: AppText.meta(t, size: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// One branch, or the provider itself when he has no branches.
  Widget _unit(
    AppTokens t, {
    required String key,
    required String name,
    required String area,
    required bool open,
  }) {
    return _UnitCard(
      api: widget.api,
      providerId: widget.provider.id,
      unitKey: key,
      name: name,
      area: area,
      open: open,
      billing: _billing[key],
      busy: _busy,
      onActivate: _activate,
      onSetOpen: _setOpen,
    );
  }
}

/// One activation unit on the sheet: the code, the days, and the switch.
class _UnitCard extends StatefulWidget {
  const _UnitCard({
    required this.api,
    required this.providerId,
    required this.unitKey,
    required this.name,
    required this.area,
    required this.open,
    required this.billing,
    required this.busy,
    required this.onActivate,
    required this.onSetOpen,
  });

  final ApiClient api;
  final String providerId;
  final String unitKey;
  final String name;
  final String area;
  final bool open;
  final ProviderBilling? billing;
  final bool busy;
  final Future<void> Function(String key, int days, String code) onActivate;
  final Future<void> Function(String branchId, bool open) onSetOpen;

  @override
  State<_UnitCard> createState() => _UnitCardState();
}

class _UnitCardState extends State<_UnitCard> {
  late final TextEditingController _code =
      TextEditingController(text: widget.billing?.code ?? '');
  late final TextEditingController _days =
      TextEditingController(text: '30');
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    _days.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final ProviderBilling? b = widget.billing;
    final bool active = b?.active ?? false;
    final bool perBranch = widget.unitKey != widget.providerId;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
      child: SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        perBranch
                            ? widget.name
                            : 'الحساب كله',
                        style: AppText.label(t, size: 14),
                      ),
                      if (widget.area.isNotEmpty)
                        Text(widget.area, style: AppText.meta(t, size: 13)),
                    ],
                  ),
                ),
                Tag(
                  label: active
                      ? 'شغال لحد ${fullDate(b!.activeUntil!)}'
                      : (b?.activeUntil == null
                          ? 'مفعّلش'
                          : 'خلص ${fullDate(b!.activeUntil!)}'),
                  tone: active ? TagTone.action : TagTone.neutral,
                ),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            AppTextField(
              controller: _code,
              label: 'كود الدفع (InstaPay)',
              hint: 'الرقم اللي المقدم بعته',
            ),
            const SizedBox(height: AppSpace.sm),
            Row(
              children: <Widget>[
                for (final int d in <int>[30, 60, 90]) ...<Widget>[
                  _daysChip(t, d),
                  const SizedBox(width: AppSpace.sm),
                ],
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            AppTextField(
              controller: _days,
              label: 'أو عدد أيام',
              hint: '30',
              keyboardType: TextInputType.number,
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: AppSpace.sm),
              Text(_error!,
                  style: TextStyle(color: t.danger, fontSize: 13)),
            ],
            const SizedBox(height: AppSpace.sm),
            Row(
              children: <Widget>[
                Expanded(
                  child: AppButton(
                    label: active ? 'مدّد' : 'فعّل',
                    height: 42,
                    busy: widget.busy,
                    onPressed: widget.busy
                        ? null
                        : () {
                            final int? days = int.tryParse(_days.text.trim());
                            if (days == null || days <= 0 || days > 3660) {
                              setState(() =>
                                  _error = 'اكتب عدد أيام صحيح.');
                              return;
                            }
                            widget.onActivate(
                                widget.unitKey, days, _code.text.trim());
                          },
                  ),
                ),
                if (perBranch) ...<Widget>[
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: AppButton(
                      label: widget.open ? 'اقفل الفرع' : 'افتح الفرع',
                      tone: AppButtonTone.outline,
                      height: 42,
                      arrow: false,
                      onPressed: widget.busy
                          ? null
                          : () => widget.onSetOpen(
                              widget.unitKey, !widget.open),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _daysChip(AppTokens t, int days) {
    final bool selected = _days.text.trim() == '$days';
    return Material(
      color: selected ? t.action : Colors.transparent,
      shape: StadiumBorder(
        side: BorderSide(color: selected ? t.action : t.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => setState(() => _days.text = '$days'),
        child: Padding(
          padding:
              const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: 8),
          child: Text(
            '$days يوم',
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
