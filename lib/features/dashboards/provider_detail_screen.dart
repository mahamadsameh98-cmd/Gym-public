import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/admin_dashboard.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import 'platform_chat_screen.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';
import 'gym_dashboard_screen.dart';
import 'provider_dashboard_screen.dart';

/// One provider, as the owner sees them.
///
/// The list only ever showed a name and a switch, which told the owner nothing
/// about who he was looking at. This page is the provider's own record: the
/// address they registered with, when the subscription started, what plan they
/// are on, and the switches that decide what their dashboard can do.
class ProviderDetailScreen extends StatefulWidget {
  const ProviderDetailScreen({
    super.key,
    required this.api,
    required this.providerId,
  });

  final ApiClient api;
  final String providerId;

  @override
  State<ProviderDetailScreen> createState() => _ProviderDetailScreenState();
}

class _ProviderDetailScreenState extends State<ProviderDetailScreen> {
  late Future<ProviderDetail> _detail =
      widget.api.providerDetail(widget.providerId);
  bool _busy = false;

  void _reload() {
    setState(() {
      _detail = widget.api.providerDetail(widget.providerId);
    });
  }

  /// The emerald a switch fills with when it is on: the lighter tint on dark
  /// so the white knob reads against it, the true emerald on ivory.
  Color _onTrack(AppTokens t) => t.isDark ? const Color(0xFF2FBF87) : t.action;

  Future<void> _toggleGrant(ProviderGrant grant, bool on) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.api.setProviderGrant(
        providerId: widget.providerId,
        grant: grant.key,
        enabled: on,
      );
      _reload();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleBranch(BranchStatus branch, bool open) async {
    if (!open) {
      final bool confirmed = await _confirmClose(branch);
      if (!confirmed) return;
    }
    await widget.api.setBranchOpen(
      gymId: widget.providerId,
      branchId: branch.id,
      open: open,
    );
    _reload();
  }

  /// Closing a branch is the one action here that changes what members can do,
  /// so it says what is standing on the branch first, and it promises nothing:
  /// no cancellation, no transfer, no refund.
  Future<bool> _confirmClose(BranchStatus branch) async {
    final bool? answer = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialog) {
        final AppTokens t = TokensScope.of(dialog);
        return AlertDialog(
          backgroundColor: t.surface,
          title: Text('تقفل ${branch.name}؟', style: AppText.title(t)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (branch.hasLiveCommitments) ...<Widget>[
                Text(
                  'على الفرع ده دلوقتي ${countLabel(branch.activeMemberships, 'عضويات', 'عضوية', 'عضوية')} '
                  'و${countLabel(branch.activeBookings, 'اشتراكات', 'اشتراك', 'اشتراكين')}.',
                  style: AppText.caption(t, size: 13),
                ),
                const SizedBox(height: 6),
                Text(
                  'الإغلاق مش بيلغي اشتراك ولا عضوية، ومفيش استرداد تلقائي. '
                  'هيتشال من البحث والاشتراكات الجديدة بس.',
                  style:
                      AppText.caption(t, size: 13).copyWith(color: t.textMuted),
                ),
              ] else
                Text(
                  'مفيش عضويات أو اشتراكات قائمة على الفرع ده. هيتشال من البحث '
                  'والاشتراكات الجديدة.',
                  style: AppText.caption(t, size: 13),
                ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialog).pop(false),
              child: const Text('سيبها'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialog).pop(true),
              child: Text('اقفل الفرع', style: TextStyle(color: t.danger)),
            ),
          ],
        );
      },
    );
    return answer ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<ProviderDetail>(
          future: _detail,
          builder: (BuildContext context, AsyncSnapshot<ProviderDetail> snap) {
            final ProviderDetail? detail = snap.data;
            if (detail == null) {
              return Center(child: CircularProgressIndicator(color: t.action));
            }
            final ManagedProvider p = detail.provider;
            return ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                ScreenHeader(title: p.name, subtitle: p.kind.label),
                // Small, at the top: enter this exact provider's own view,
                // read-only. Only a gym has that dashboard today, so the other
                // kinds do not get a control that would open the wrong one.
                // Every kind can be opened as its own owner sees it. A preview
                // that cannot be opened for a coach tells the owner nothing
                // about whether a coach can work from the app.
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg, AppSpace.sm, AppSpace.lg, 0),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AppButton(
                      key: const Key('provider-preview'),
                      label: 'معاينة',
                      tone: AppButtonTone.ghost,
                      arrow: false,
                      expand: false,
                      height: 34,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (BuildContext _) =>
                              p.kind == ProviderKind.gym
                                  ? GymDashboardScreen(
                                      api: widget.api,
                                      gymId: p.accountId,
                                      preview: true,
                                    )
                                  : ProviderDashboardScreen(
                                      api: widget.api,
                                      providerId: p.accountId,
                                      preview: true,
                                    ),
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Text('بيانات المقدم',
                                style: AppText.h2(t, size: 16)),
                            const Spacer(),
                            Tag(
                              label: p.active ? 'شغال' : 'موقوف',
                              tone: p.active ? TagTone.action : TagTone.neutral,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpace.sm),
                        KeyValueRow(
                            key: const Key('provider-email'),
                            label: 'إيميل التسجيل',
                            singleLine: true,
                            value: p.email.isEmpty ? 'مش مسجل' : p.email),
                        // The number he registered with, next to the address:
                        // the owner finds a provider by it.
                        KeyValueRow(
                            key: const Key('provider-phone'),
                            label: 'رقم التسجيل',
                            value:
                                p.phone.isEmpty ? 'مش مسجل' : ltr(p.phone),
                            ltr: true),
                        KeyValueRow(
                            label: 'بدأ الاشتراك',
                            value: p.since == null
                                ? 'مش مسجل'
                                : fullDate(p.since!)),
                        KeyValueRow(label: 'الخطة', value: p.subscription),
                        KeyValueRow(
                          label: 'الباقي',
                          value: p.daysLeft >= 0
                              ? countLabel(p.daysLeft, 'أيام', 'يوم', 'يومين')
                              : 'خلص',
                        ),
                      ],
                    ),
                  ),
                ),
                if (p.kind == ProviderKind.gym) ...<Widget>[
                  const SectionHeader(title: 'كلّم الجيم'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                    child: AppButton(
                      key: const Key('owner-open-gym-chat'),
                      label: 'افتح المحادثة',
                      arrow: false,
                      expand: false,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => PlatformChatScreen(
                            api: widget.api,
                            gymId: p.id,
                            title: p.name,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
                SectionHeader(
                  title: 'الاشتراك',
                  meta: p.covered ? 'متغطي' : 'مش متغطي',
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: SurfaceCard(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: <Widget>[
                        // What he bought, when it ends, and how long is left,
                        // in that order. A hand-granted period has no plan
                        // name, and says so rather than borrowing one.
                        _periodRow(
                          t,
                          label: 'الخطة المدفوعة',
                          primary: p.daysLeft > 0
                              ? '${p.subscription.trim().isEmpty ? 'من غير خطة مسجلة' : p.subscription} · بينتهي ${_longDate(DateTime.now().add(Duration(days: p.daysLeft)))}'
                              : 'مفيش خطة سارية',
                          secondary: p.daysLeft > 0
                              ? '${countLabel(p.daysLeft, 'أيام', 'يوم', 'يومين')} فاضل'
                              : '',
                          key: const Key('provider-paid-period'),
                        ),
                        Divider(height: 1, color: t.border),
                        _periodRow(
                          t,
                          label: 'الفترة المجانية',
                          primary: p.freeOpenEnded
                              ? 'مفتوحة من غير نهاية'
                              : (p.freeUntil == null
                                  ? 'مفيش'
                                  : (p.freePeriodRunning
                                      ? 'لحد ${_longDate(p.freeUntil!)}'
                                      : 'خلصت ${_longDate(p.freeUntil!)}')),
                          secondary: p.freeOpenEnded || p.freeUntil == null
                              ? ''
                              : (p.freePeriodRunning
                                  ? '${countLabel(p.freeUntil!.difference(DateTime.now()).inDays, 'أيام', 'يوم', 'يومين')} فاضل'
                                  : ''),
                          key: const Key('provider-free-period'),
                        ),
                      ],
                    ),
                  ),
                ),
                SectionHeader(
                  title: 'الصلاحيات',
                  meta: 'مفتوحة لحد ما تقفلها',
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: SurfaceCard(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: <Widget>[
                        // A plain row and a Switch: a ListTile inside the card
                        // paints its ink on the card's own box and trips the
                        // framework's assertion in debug.
                        for (final ProviderGrant g in grantsFor(p.kind))
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: AppSpace.md, vertical: 6),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(g.label,
                                          style: AppText.label(t, size: 13.5)),
                                      Text(
                                        p.grantOn(g.key) ? 'مفتوحة' : 'مقفولة',
                                        style: AppText.meta(t, size: 13),
                                      ),
                                    ],
                                  ),
                                ),
                                // On is the confident state: a bright emerald
                                // track with a white knob. Off is quiet, so a
                                // closed switch cannot be mistaken for the
                                // active one while scanning the list.
                                Switch(
                                  value: p.grantOn(g.key),
                                  activeThumbColor: Colors.white,
                                  activeTrackColor: _onTrack(t),
                                  inactiveThumbColor: t.textMuted,
                                  inactiveTrackColor: t.surface,
                                  trackOutlineColor:
                                      WidgetStateProperty.resolveWith<Color>(
                                          (Set<WidgetState> states) =>
                                              states.contains(
                                                      WidgetState.selected)
                                                  ? _onTrack(t)
                                                  : t.border),
                                  onChanged: _busy
                                      ? null
                                      : (bool on) => _toggleGrant(g, on),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg, AppSpace.sm, AppSpace.lg, 0),
                  child: Text(
                    // Two different clocks, said apart: the plan runs out on
                    // its own date, a permission stays as the owner left it.
                    'الصلاحيات مالهاش ميعاد: بتفضل زي ما إنت سايبها. '
                    'الخطة اللي باقيها ${p.daysLeft >= 0 ? countLabel(p.daysLeft, 'أيام', 'يوم', 'يومين') : 'خلصت'} هي اللي ليها ميعاد.',
                    style: AppText.caption(t, size: 13)
                        .copyWith(color: t.textMuted),
                  ),
                ),
                if (p.kind == ProviderKind.gym) ...<Widget>[
                  SectionHeader(
                    title: 'الفروع',
                    meta: countLabel(
                        detail.branches.length, 'فروع', 'فرع', 'فرعين'),
                  ),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                    child: SurfaceCard(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: <Widget>[
                          for (int i = 0;
                              i < detail.branches.length;
                              i++) ...<Widget>[
                            if (i > 0) Divider(height: 1, color: t.border),
                            _branchRow(t, detail.branches[i]),
                          ],
                        ],
                      ),
                    ),
                  ),
                ] else
                  const SizedBox(height: AppSpace.xxl),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _branchRow(AppTokens t, BranchStatus b) {
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.md, vertical: AppSpace.xs),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(b.name, style: AppText.label(t, size: 13.5)),
                Text(
                  '${b.area} · ${countLabel(b.activeMemberships, 'عضويات', 'عضوية', 'عضوية')}'
                  ' · ${countLabel(b.activeBookings, 'اشتراكات', 'اشتراك', 'اشتراكين')}',
                  style: AppText.meta(t, size: 13),
                ),
              ],
            ),
          ),
          Tag(
            label: b.open ? 'مفتوح' : 'مقفول',
            tone: b.open ? TagTone.action : TagTone.neutral,
          ),
          const SizedBox(width: AppSpace.sm),
          AppButton(
            label: b.open ? 'اقفله' : 'افتحه',
            tone: AppButtonTone.outline,
            height: 32,
            // Inside a row the button must size to its label; expanding asks
            // for an infinite width and the whole card fails to lay out.
            expand: false,
            onPressed: () => _toggleBranch(b, !b.open),
          ),
        ],
      ),
    );
  }

  Widget _periodRow(
    AppTokens t, {
    required String label,
    required String primary,
    required String secondary,
    Key? key,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.md, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(label, style: AppText.label(t, size: 13)),
                if (secondary.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(secondary,
                        style: AppText.meta(t, size: 13)
                            .copyWith(color: t.textMuted)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.md),
          Flexible(
            child: Text(
              primary,
              key: key,
              textAlign: TextAlign.end,
              style: AppText.meta(t, size: 13),
            ),
          ),
        ],
      ),
    );
  }

  static const List<String> _months = <String>[
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  /// A date read out on a call: 24 يناير 2027.
  static String _longDate(DateTime d) =>
      '${d.day} ${_months[d.month - 1]} ${d.year}';
}
