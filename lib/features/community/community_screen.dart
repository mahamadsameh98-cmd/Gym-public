import 'package:flutter/material.dart';
import '../../data/api_client.dart';
import '../../models/admin_dashboard.dart';
import '../../models/community_group.dart';
import '../../models/gym.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';
import '../../data/community/community_source.dart';
import '../../util/format.dart';

const _icons = <String, IconData>{
  'training': Icons.fitness_center,
  'team': Icons.groups_outlined,
  'gym': Icons.location_on_outlined,
  'chat': Icons.forum_outlined
};
const _pad = EdgeInsets.fromLTRB(16, 0, 16, 8);
String _label(CommunityScope scope) => switch (scope) {
      CommunityScope.platform => 'كل الأعضاء المؤهلين',
      CommunityScope.gym => 'أعضاء الجيم',
      CommunityScope.coach => 'عملاء المدرب'
    };
String _join(GroupDecision decision) => switch (decision) {
      GroupDecision.none => 'اطلب الانضمام',
      GroupDecision.pending => 'الطلب مستني الموافقة',
      GroupDecision.approved => 'عضو',
      GroupDecision.declined => 'الطلب اترفض'
    };

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key, required this.api});
  final ApiClient api;
  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  final _search = TextEditingController();
  late Future<({
    GroupAuthority? who,
    bool create,
    List<CommunityGroup> rows,
    bool fromCache,
    DateTime? cachedAt
  })> _data = _load();
  Future<({
    GroupAuthority? who,
    bool create,
    List<CommunityGroup> rows,
    bool fromCache,
    DateTime? cachedAt
  })> _load() async {
    final who = await widget.api.communityAuthority();
    if (who == null) {
      return (
        who: null,
        create: false,
        rows: <CommunityGroup>[],
        fromCache: false,
        cachedAt: null
      );
    }
    // The list, and whether it is this device's last copy of it: a member with
    // no signal still sees the groups he is in, and the screen says the list
    // is old instead of showing an error or an empty community.
    final CommunityList list =
        await widget.api.communityGroupsWithState(search: _search.text);
    return (
      who: who,
      create: await widget.api.canCreateCommunityGroup(),
      rows: list.groups,
      fromCache: list.fromCache,
      cachedAt: list.cachedAt
    );
  }

  void _refresh() => setState(() {
        _data = _load();
      });
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _open(Widget child) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => child));
    if (mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final t = TokensScope.of(context);
    return Scaffold(
        backgroundColor: t.background,
        body: SafeArea(
            child: FutureBuilder(
                future: _data,
                builder: (context, snap) {
                  final d = snap.data;
                  return ListView(children: <Widget>[
                    const ScreenHeader(
                        title: 'الجروبات',
                        subtitle: 'نسخة تجربة على الجهاز ده بس'),
                    if (snap.hasError)
                      Padding(
                          padding: _pad,
                          child: AppButton(
                              label: 'جرّب تاني', onPressed: _refresh))
                    else if (d == null)
                      const Center(child: CircularProgressIndicator())
                    else if (d.who == null)
                      Padding(
                          padding: _pad,
                          child: SurfaceCard(
                              child: Text('سجّل دخول عشان تفتح الجروبات.',
                                  style: AppText.body(t))))
                    else ...[
                      if (d.create)
                        Padding(
                            padding: _pad,
                            child: AppButton(
                                label: 'اعمل جروب',
                                onPressed: () => _open(_GroupEditor(
                                    api: widget.api, who: d.who!)))),
                      if (d.who!.owner)
                        Padding(
                            padding: _pad,
                            child: AppButton(
                                label: 'صلاحيات مقدمي الخدمة',
                                tone: AppButtonTone.outline,
                                onPressed: () =>
                                    _open(_GroupGrants(api: widget.api)))),
                      if (d.who!.premium || d.create || d.rows.isNotEmpty) ...[
                        Padding(
                            padding: _pad,
                            child: SurfaceCard(
                                child: Column(children: [
                              AppTextField(
                                  controller: _search,
                                  label: 'اسم الجروب',
                                  hint: 'دوّر بالاسم'),
                              const SizedBox(height: 8),
                              AppButton(
                                  label: 'دوّر',
                                  tone: AppButtonTone.outline,
                                  onPressed: _refresh)
                            ]))),
                        if (d.fromCache)
                          Padding(
                              padding: _pad,
                              child: Text(
                                d.cachedAt == null
                                    ? 'مفيش نت دلوقتي: دي آخر قائمة محفوظة على الجهاز.'
                                    : 'مفيش نت دلوقتي: دي آخر قائمة محفوظة على الجهاز من ${weekdayName(d.cachedAt!)} ${shortDate(d.cachedAt!)} الساعة ${clockTime(d.cachedAt!)}.',
                                key: const Key('community-cached'),
                                style: AppText.caption(t, size: 12)
                                    .copyWith(color: t.textMuted),
                              )),
                        if (d.rows.isEmpty)
                          Padding(
                              padding: _pad,
                              child: SurfaceCard(
                                  child: Text(
                                      d.fromCache
                                          ? 'مفيش جروبات في القائمة المحفوظة.'
                                          : 'مفيش جروبات متاحة للحساب ده بالبحث الحالي.',
                                      style: AppText.body(t)))),
                        for (final g in d.rows)
                          Padding(
                              padding: _pad,
                              child: SurfaceCard(
                                  onTap: () => _open(_GroupView(
                                      api: widget.api,
                                      initial: g,
                                      owner: d.who!.owner)),
                                  child: Row(children: [
                                    CircleAvatar(
                                        backgroundColor: t.actionSoft,
                                        child: Icon(_icons[g.icon],
                                            color: t.text)),
                                    const SizedBox(width: 10),
                                    Expanded(
                                        child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                          Text(g.name,
                                              style: AppText.h2(t, size: 16)),
                                          Text(
                                              '${g.memberCount} عضو · ${_label(g.scope)}',
                                              style: AppText.meta(t))
                                        ])),
                                    if (g.suspended)
                                      const Tag(label: 'موقوف')
                                    else if (g.join == GroupDecision.pending)
                                      const Tag(label: 'مستني'),
                                  ]))),
                      ] else
                        Padding(
                            padding: _pad,
                            child: SurfaceCard(
                                child: Text(
                                    'الاشتراك المميز بيفتح لك البحث عن الجروبات المتاحة وطلب الانضمام. دخول أي جروب محتاج موافقة المشرف.',
                                    style: AppText.body(t)))),
                    ],
                  ]);
                })));
  }
}

class _GroupEditor extends StatefulWidget {
  const _GroupEditor({required this.api, required this.who, this.existing});
  final ApiClient api;
  final GroupAuthority who;
  final CommunityGroup? existing;
  @override
  State<_GroupEditor> createState() => _GroupEditorState();
}

class _GroupEditorState extends State<_GroupEditor> {
  late final TextEditingController _name =
      TextEditingController(text: widget.existing?.name);
  late String _icon = widget.existing?.icon ?? 'training';
  late final CommunityScope _scope = widget.existing?.scope ??
      (widget.who.owner ? CommunityScope.platform : widget.who.providerScope!);
  late Future<String?> _actualScope = _getScope();
  bool _busy = false;
  String? _error;
  Future<String?> _getScope() async {
    if (widget.existing != null) return widget.existing!.scopeId;
    if (_scope == CommunityScope.platform) return '';
    return widget.api.communityCreationScope();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save(String scopeId) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (widget.existing != null) {
        await widget.api
            .editCommunityGroup(widget.existing!.id, _name.text, _icon);
      } else {
        await widget.api
            .createCommunityGroup(_name.text, _icon, _scope, scopeId);
      }
      if (mounted) Navigator.of(context).pop();
    } on GroupNotice catch (e) {
      if (mounted)
        setState(() {
          _error = e.message;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _error = 'مقدرناش نحفظ التغيير.';
        });
    } finally {
      if (mounted)
        setState(() {
          _busy = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TokensScope.of(context);
    return Scaffold(
        backgroundColor: t.background,
        body: SafeArea(
            child: ListView(children: [
          ScreenHeader(
              title: widget.existing == null ? 'جروب جديد' : 'تعديل الجروب',
              subtitle: _label(_scope)),
          Padding(
              padding: _pad,
              child: SurfaceCard(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    AppTextField(controller: _name, label: 'اسم الجروب'),
                    const SizedBox(height: 10),
                    Text('الأيقونة', style: AppText.label(t)),
                    const SizedBox(height: 4),
                    Wrap(spacing: 8, children: [
                      for (final e in _icons.entries)
                        ChoiceChip(
                            selected: _icon == e.key,
                            showCheckmark: false,
                            shape: const StadiumBorder(),
                            label:
                                Icon(e.value, semanticLabel: _iconLabel(e.key)),
                            onSelected: (_) => setState(() => _icon = e.key))
                    ]),
                    if (_error != null) Text(_error!, style: AppText.body(t)),
                    const SizedBox(height: 12),
                    FutureBuilder(
                        future: _actualScope,
                        builder: (context, snap) => AppButton(
                            label: 'احفظ',
                            busy: _busy,
                            onPressed:
                                snap.hasData ? () => _save(snap.data!) : null)),
                  ]))),
        ])));
  }

  String _iconLabel(String id) => switch (id) {
        'training' => 'تمرين',
        'team' => 'فريق',
        'gym' => 'جيم',
        _ => 'رسايل'
      };
}

class _GroupView extends StatefulWidget {
  const _GroupView(
      {required this.api, required this.initial, required this.owner});
  final ApiClient api;
  final CommunityGroup initial;
  final bool owner;
  @override
  State<_GroupView> createState() => _GroupViewState();
}

class _GroupViewState extends State<_GroupView> {
  late Future<
      ({
        CommunityGroup? group,
        List<GroupApplicant> people,
        GroupAuthority? who
      })> _data = _load();
  bool _busy = false;
  Future<
      ({
        CommunityGroup? group,
        List<GroupApplicant> people,
        GroupAuthority? who
      })> _load() async {
    final who = await widget.api.communityAuthority();
    final group = (await widget.api.communityGroups())
        .where((g) => g.id == widget.initial.id)
        .firstOrNull;
    return (
      group: group,
      people: group?.canManage == true
          ? await widget.api.communityApplicants(group!.id)
          : <GroupApplicant>[],
      who: who
    );
  }

  void _refresh() => setState(() {
        _data = _load();
      });
  Future<void> _run(Future<void> Function() run) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await run();
      if (mounted) _refresh();
    } on GroupNotice catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('العملية ماكملتش.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TokensScope.of(context);
    return Scaffold(
        backgroundColor: t.background,
        body: SafeArea(
            child: FutureBuilder(
                future: _data,
                builder: (context, snap) {
                  final d = snap.data;
                  final g = d?.group;
                  return ListView(children: [
                    ScreenHeader(title: g?.name ?? widget.initial.name),
                    if (snap.hasError || (d != null && g == null))
                      Padding(
                          padding: _pad,
                          child: SurfaceCard(
                              child: Text('الجروب مش متاح للحساب ده دلوقتي.',
                                  style: AppText.body(t))))
                    else if (g == null)
                      const Center(child: CircularProgressIndicator())
                    else ...[
                      Padding(
                          padding: _pad,
                          child: SurfaceCard(
                              child: Row(children: [
                            Icon(_icons[g.icon]),
                            const SizedBox(width: 10),
                            Expanded(
                                child: Text(
                                    '${_label(g.scope)} · ${g.memberCount} عضو',
                                    style: AppText.body(t)))
                          ]))),
                      if (g.suspended)
                        const Padding(
                            padding: _pad,
                            child: SurfaceCard(
                                child: Text('الجروب موقوف من الإدارة.'))),
                      if (!g.suspended && !g.canManage)
                        Padding(
                            padding: _pad,
                            child: g.join == GroupDecision.none
                                ? AppButton(
                                    label: _join(g.join),
                                    onPressed: _busy
                                        ? null
                                        : () => _run(() => widget.api
                                            .requestCommunityJoin(g.id)))
                                : SurfaceCard(
                                    child: Text(_join(g.join),
                                        style: AppText.body(t)))),
                      if (g.canManage) ...[
                        Padding(
                            padding: _pad,
                            child: AppButton(
                                label: 'عدّل الاسم والأيقونة',
                                tone: AppButtonTone.outline,
                                onPressed: () async {
                                  await Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                          builder: (_) => _GroupEditor(
                                              api: widget.api,
                                              who: d!.who!,
                                              existing: g)));
                                  if (mounted) _refresh();
                                })),
                        if (!g.suspended) ...[
                          const SectionHeader(title: 'طلبات الانضمام'),
                          if (d!.people
                              .every((a) => a.state != GroupDecision.pending))
                            const Padding(
                                padding: _pad,
                                child: SurfaceCard(
                                    child: Text('مفيش طلبات مستنية.'))),
                          for (final a in d.people
                              .where((a) => a.state == GroupDecision.pending))
                            Padding(
                                padding: _pad,
                                child: SurfaceCard(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                      Text(a.name,
                                          style: AppText.h2(t, size: 16)),
                                      const SizedBox(height: 8),
                                      Row(children: [
                                        Expanded(
                                            child: AppButton(
                                                label: 'اقبل',
                                                arrow: false,
                                                onPressed: _busy
                                                    ? null
                                                    : () => _run(() => widget
                                                        .api
                                                        .decideCommunityJoin(
                                                            g.id,
                                                            a.id,
                                                            true)))),
                                        const SizedBox(width: 8),
                                        Expanded(
                                            child: AppButton(
                                                label: 'ارفض',
                                                arrow: false,
                                                tone: AppButtonTone.destructive,
                                                onPressed: _busy
                                                    ? null
                                                    : () => _run(() => widget
                                                        .api
                                                        .decideCommunityJoin(
                                                            g.id,
                                                            a.id,
                                                            false))))
                                      ])
                                    ]))),
                        ],
                        if (d!.who!.owner || d.who!.memberId == g.ownerId) ...[
                          const SectionHeader(title: 'الإشراف'),
                          Padding(
                              padding: _pad,
                              child: AppButton(
                                  label: 'شيل المشرف المعيّن',
                                  tone: AppButtonTone.ghost,
                                  onPressed: _busy
                                      ? null
                                      : () => _run(() => widget.api
                                          .setCommunityModerator(g.id, null)))),
                          for (final a in d.people
                              .where((a) => a.state == GroupDecision.approved))
                            Padding(
                                padding: _pad,
                                child: AppButton(
                                    label: 'عيّن ${a.name} مشرف',
                                    tone: AppButtonTone.outline,
                                    onPressed: _busy
                                        ? null
                                        : () => _run(() => widget.api
                                            .setCommunityModerator(
                                                g.id, a.id)))),
                        ],
                        if (d.who!.owner)
                          Padding(
                              padding: _pad,
                              child: AppButton(
                                  label: g.suspended
                                      ? 'شغّل الجروب'
                                      : 'وقّف الجروب',
                                  tone: g.suspended
                                      ? AppButtonTone.outline
                                      : AppButtonTone.destructive,
                                  onPressed: _busy
                                      ? null
                                      : () => _run(() => widget.api
                                          .suspendCommunityGroup(
                                              g.id, !g.suspended)))),
                      ],
                    ],
                  ]);
                })));
  }
}

class _GroupGrants extends StatefulWidget {
  const _GroupGrants({required this.api});
  final ApiClient api;
  @override
  State<_GroupGrants> createState() => _GroupGrantsState();
}

class _GroupGrantsState extends State<_GroupGrants> {
  late final Future<({List<ProviderInvite> invites, List<Gym> gyms})> _data =
      _load();
  Future<({List<ProviderInvite> invites, List<Gym> gyms})> _load() async => (
        invites: await widget.api.providerInvites(),
        gyms: await widget.api.gyms()
      );
  Future<void> _set(ProviderInvite invite, String? scope) async {
    try {
      await widget.api.grantCommunityCreation(invite.providerId, scope);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:
                Text(scope == null ? 'الصلاحية اتشالت.' : 'الصلاحية اتحفظت.')));
    } on GroupNotice catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TokensScope.of(context);
    return Scaffold(
        backgroundColor: t.background,
        body: SafeArea(
            child: FutureBuilder(
                future: _data,
                builder: (context, snap) {
                  final d = snap.data;
                  return ListView(children: [
                    const ScreenHeader(
                        title: 'صلاحية إنشاء الجروبات',
                        subtitle: 'صاحب المنصة هو اللي بيديها'),
                    if (snap.hasError)
                      const Padding(
                          padding: _pad,
                          child: SurfaceCard(child: Text('القائمة ما فتحتش.')))
                    else if (d == null)
                      const Center(child: CircularProgressIndicator())
                    else ...[
                      if (d.invites
                          .every((i) => i.kind == ProviderKind.nutritionist))
                        const Padding(
                            padding: _pad,
                            child: SurfaceCard(
                                child: Text(
                                    'مفيش حساب جيم أو مدرب معمول على الجهاز ده.'))),
                      for (final i in d.invites
                          .where((i) => i.kind != ProviderKind.nutritionist))
                        Padding(
                            padding: _pad,
                            child: SurfaceCard(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text(i.name, style: AppText.h2(t, size: 16)),
                                  const SizedBox(height: 5),
                                  Text(i.kind.label, style: AppText.meta(t)),
                                  const SizedBox(height: 8),
                                  AppButton(
                                      label: 'حدّد النطاق وادّي الصلاحية',
                                      tone: AppButtonTone.outline,
                                      onPressed: () async {
                                        if (i.kind == ProviderKind.coach) {
                                          await _set(i, i.providerId);
                                          return;
                                        }
                                        final gym = await showModalBottomSheet<
                                                Gym>(
                                            context: context,
                                            builder: (ctx) => SafeArea(
                                                    child: ListView(
                                                        shrinkWrap: true,
                                                        children: [
                                                      for (final g in d.gyms)
                                                        ListTile(
                                                            title: Text(g.name),
                                                            onTap: () =>
                                                                Navigator.of(
                                                                        ctx)
                                                                    .pop(g))
                                                    ])));
                                        if (gym != null) await _set(i, gym.id);
                                      }),
                                  AppButton(
                                      label: 'شيل الصلاحية',
                                      tone: AppButtonTone.ghost,
                                      onPressed: () => _set(i, null)),
                                ]))),
                    ],
                  ]);
                })));
  }
}
