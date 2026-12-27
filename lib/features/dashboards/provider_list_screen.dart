import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/admin_dashboard.dart';
import '../../models/community_group.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';
import 'provider_detail_screen.dart';

/// One role's providers, opened from the admin panel.
///
/// The panel shows four entries, one per role, and each one opens its own list:
/// stacking all four lists on one page made the owner scroll past three
/// sections to reach the one he wanted.
class ProviderListScreen extends StatefulWidget {
  const ProviderListScreen({super.key, required this.api, required this.kind});

  final ApiClient api;
  final ProviderKind kind;

  @override
  State<ProviderListScreen> createState() => _ProviderListScreenState();
}

class _ProviderListScreenState extends State<ProviderListScreen> {
  late Future<AdminDashboard> _data = widget.api.adminDashboard();

  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() {
      _data = widget.api.adminDashboard();
    });
  }

  /// The owner types the number a provider registered with. A number that
  /// matches a provider opens its page; one that matches nothing says so and
  /// creates no record.
  Future<void> _addByPhone() async {
    final TextEditingController phone = TextEditingController();
    String? error;
    final bool? open = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setInner) => AlertDialog(
          backgroundColor: TokensScope.of(context).card,
          title: const Text('إضافة بالرقم'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text('اكتب رقم الموبايل اللي المقدم مسجل بيه.'),
              const SizedBox(height: 10),
              TextField(
                key: const Key('add-provider-phone'),
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(hintText: '01012345678'),
              ),
              if (error != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(error!,
                    key: const Key('add-provider-error'),
                    style: TextStyle(
                        color: TokensScope.of(context).danger, fontSize: 12)),
              ],
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('إلغاء'),
            ),
            TextButton(
              key: const Key('add-provider-submit'),
              onPressed: () async {
                try {
                  await widget.api.addProviderByPhone(phone.text);
                  if (context.mounted) {
                    Navigator.of(context).pop(true);
                  }
                } on GroupNotice catch (e) {
                  setInner(() => error = e.message);
                }
              },
              child: const Text('إضافة'),
            ),
          ],
        ),
      ),
    );
    if (open != true) {
      return;
    }
    final ManagedProvider p = await widget.api.addProviderByPhone(phone.text);
    if (!mounted) {
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) =>
            ProviderDetailScreen(api: widget.api, providerId: p.id),
      ),
    );
    _reload();
  }

  /// The capabilities this provider has open, by their owner-facing names.
  String _grantSummary(ManagedProvider p) {
    final List<String> on = <String>[
      for (final ProviderGrant g in grantsFor(p.kind))
        if (p.grantOn(g.key)) g.label,
    ];
    return on.isEmpty ? 'مفيش صلاحيات مفتوحة' : 'مفتوح: ${on.join('، ')}';
  }

  Future<void> _toggle(ManagedProvider p) async {
    await widget.api
        .setProviderSuspended(providerId: p.id, suspended: p.active);
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<AdminDashboard>(
          future: _data,
          builder: (BuildContext context, AsyncSnapshot<AdminDashboard> snap) {
            final AdminDashboard? d = snap.data;
            if (d == null) {
              return Center(child: CircularProgressIndicator(color: t.action));
            }
            final List<ManagedProvider> rows = d.providers
                .where((ManagedProvider p) => p.kind == widget.kind)
                .toList();
            final String q = _query.trim().toLowerCase();
            final List<ManagedProvider> shown = q.isEmpty
                ? rows
                : rows
                    .where((ManagedProvider p) =>
                        p.name.toLowerCase().contains(q) ||
                        p.email.toLowerCase().contains(q) ||
                        p.phone.replaceAll(' ', '').contains(q))
                    .toList();
            return ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                ScreenHeader(
                  title: kindTitle(widget.kind),
                  subtitle: countLabel(rows.length, 'مقدمين', 'مقدم', 'مقدمين'),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg, 0, AppSpace.lg, AppSpace.md),
                  child: AppTextField(
                    key: const Key('provider-search'),
                    controller: _search,
                    hint: 'دوّر بالاسم أو الإيميل أو رقم الموبايل',
                    onChanged: (String v) => setState(() => _query = v),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: AppButton(
                    label: 'إضافة بالرقم',
                    arrow: false,
                    expand: false,
                    onPressed: _addByPhone,
                  ),
                ),
                const SizedBox(height: AppSpace.sm),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: SurfaceCard(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: <Widget>[
                        for (int i = 0; i < shown.length; i++) ...<Widget>[
                          if (i > 0) Divider(height: 1, color: t.border),
                          _row(t, shown[i]),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.xxl),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _row(AppTokens t, ManagedProvider p) {
    final String left = p.daysLeft >= 0
        ? 'باقي ${countLabel(p.daysLeft, 'أيام', 'يوم', 'يومين')}'
        : 'خلص من ${countLabel(p.daysLeft.abs(), 'أيام', 'يوم', 'يومين')}';
    // The suspend button is a sibling of the row's tap target, not a child of
    // it. Inside the InkWell one tap on «إيقاف» both stopped the provider and
    // pushed its page, which reads as a broken control.
    return Row(
      children: <Widget>[
        Expanded(
          child: InkWell(
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (BuildContext _) => ProviderDetailScreen(
                    api: widget.api,
                    providerId: p.id,
                  ),
                ),
              );
              _reload();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.md, vertical: AppSpace.xs),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(p.name, style: AppText.label(t, size: 13.5)),
                        Text('${p.subscription} · $left',
                            style: AppText.meta(t, size: 13)),
                        // What this provider can actually do, on the row: the
                        // owner reads the state without opening each one.
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            _grantSummary(p),
                            style: AppText.caption(t, size: 13)
                                .copyWith(color: t.textMuted),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Tag(
                    label: p.active ? 'شغال' : 'موقوف',
                    tone: p.active ? TagTone.action : TagTone.neutral,
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(end: AppSpace.md),
          child: AppButton(
            key: Key('provider-toggle-${p.id}'),
            label: p.active ? 'إيقاف' : 'تشغيل',
            tone: AppButtonTone.outline,
            height: 32,
            expand: false,
            arrow: false,
            onPressed: () => _toggle(p),
          ),
        ),
      ],
    );
  }
}

/// The name of a role's list, in one place so the panel and the list agree.
String kindTitle(ProviderKind kind) {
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
