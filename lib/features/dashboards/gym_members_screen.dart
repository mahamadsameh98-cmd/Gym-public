// The gym's members and their visits, read from the database rather than from
// the device: these are the people who paid him, and the list has to be the
// same on his phone, his desk and a new install.
//
// A member appears here because he accepted a scan, and a visit appears because
// the gym recorded it at the door.

import 'package:flutter/material.dart';

import '../../data/ledger/member_ledger_repository.dart';
import '../../data/ledger/membership_requests_repository.dart';
import '../../models/plan.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

class GymMembersScreen extends StatefulWidget {
  const GymMembersScreen({
    super.key,
    required this.gymId,
    required this.ledger,
    this.now,
    this.requests,
    this.plans,
  });

  final String gymId;
  final MemberLedgerApi ledger;

  /// What members have asked to join, and the plans this gym sells. A request
  /// is answered by opening a membership here, with the gym's own price: the
  /// app never sells a membership the gym has not opened.
  final MembershipRequestsApi? requests;
  final Future<List<PlanOffer>> Function()? plans;

  /// Fixed clock for tests, so «باقي كام يوم» is not a moving number.
  final DateTime? now;

  @override
  State<GymMembersScreen> createState() => _GymMembersScreenState();
}

class _GymMembersScreenState extends State<GymMembersScreen> {
  late Future<List<MembershipRecord>> _members =
      widget.ledger.membershipsAtGym(widget.gymId);
  late Future<List<VisitRecord>> _visits =
      widget.ledger.visitsAtGym(widget.gymId);
  String _message = '';
  late Future<List<MembershipRequestRecord>> _requests = _loadRequests();

  Future<List<MembershipRequestRecord>> _loadRequests() async {
    final MembershipRequestsApi? api = widget.requests;
    if (api == null) {
      return <MembershipRequestRecord>[];
    }
    try {
      return await api.pendingAtGym(widget.gymId);
    } catch (_) {
      return <MembershipRequestRecord>[];
    }
  }

  /// The gym opens the membership the member asked for, with its own plan.
  Future<void> _openFor(MembershipRequestRecord r) async {
    final Future<List<PlanOffer>> Function()? loader = widget.plans;
    if (loader == null) {
      return;
    }
    final List<PlanOffer> offers = await loader();
    if (!mounted) {
      return;
    }
    if (offers.isEmpty) {
      setState(() => _message = 'الجيم لسه محددش أسعاره، فمفيش خطة تفتحها.');
      return;
    }
    final PlanOffer? picked = await showModalBottomSheet<PlanOffer>(
      context: context,
      backgroundColor: TokensScope.of(context).elevated,
      builder: (BuildContext context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
              child: Text('افتح اشتراك ${r.memberName} بإيه؟',
                  style: AppText.title(TokensScope.of(context), size: 16)),
            ),
            for (final PlanOffer o in offers)
              ListTile(
                key: Key('request-plan-${o.plan.id}'),
                title: Text(o.plan.name),
                subtitle: Text(o.plan.durationLabel),
                trailing: Text('${o.price} جنيه'),
                onTap: () => Navigator.of(context).pop(o),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) {
      return;
    }
    final DateTime now = DateTime.now().toUtc();
    try {
      await widget.ledger.openMembership(MembershipRecord(
        memberId: r.memberId,
        gymId: widget.gymId,
        gymName: r.gymName,
        planName: picked.plan.name,
        status: 'شغال',
        startedAt: now,
        endsAt: now.add(Duration(days: picked.plan.days)),
        priceEgp: picked.price,
        memberName: r.memberName,
      ));
      await widget.requests?.answer(r.id, status: 'اتفتح');
      if (!mounted) {
        return;
      }
      setState(() {
        _message = 'اتفتح لـ${r.memberName} ${picked.plan.name}.';
        _requests = _loadRequests();
        _members = widget.ledger.membershipsAtGym(widget.gymId);
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _message = 'الاشتراك مفتحش. جرّب تاني.');
    }
  }

  DateTime get _now => widget.now ?? DateTime.now().toUtc();

  int _daysLeft(MembershipRecord m) {
    final int days = m.endsAt.difference(_now).inDays;
    return days < 0 ? 0 : days;
  }

  Future<void> _recordVisit(MembershipRecord m) async {
    try {
      await widget.ledger.recordVisit(VisitRecord(
        id: '',
        memberId: m.memberId,
        gymId: widget.gymId,
        at: _now,
        minutes: 0,
      ));
      if (!mounted) {
        return;
      }
      setState(() {
        _visits = widget.ledger.visitsAtGym(widget.gymId);
        _message = 'اتسجّل دخول ${m.memberName.isEmpty ? 'العضو' : m.memberName}.';
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _message = 'الدخول ماسجّلش. جرّب تاني.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<MembershipRecord>>(
          future: _members,
          builder: (BuildContext context,
              AsyncSnapshot<List<MembershipRecord>> snap) {
            final List<MembershipRecord>? members = snap.data;
            return ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                const ScreenHeader(
                  title: 'أعضاء الجيم',
                  subtitle: 'اللي فتحوا اشتراك هنا، ودخولهم',
                ),
                if (_message.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.lg),
                    child: Text(_message,
                        style: AppText.meta(t, size: 13)
                            .copyWith(color: t.action)),
                  ),
                // Who asked to join, before who is already in: a man standing
                // at the desk is the reason this screen is open.
                if (widget.requests != null)
                  FutureBuilder<List<MembershipRequestRecord>>(
                    future: _requests,
                    builder: (BuildContext context,
                        AsyncSnapshot<List<MembershipRequestRecord>> rs) {
                      final List<MembershipRequestRecord> rows =
                          rs.data ?? const <MembershipRequestRecord>[];
                      if (rows.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const SectionHeader(title: 'طلبات اشتراك'),
                          for (final MembershipRequestRecord r in rows)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                  AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
                              child: SurfaceCard(
                                key: Key('request-${r.id}'),
                                child: Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            r.memberName.isEmpty
                                                ? 'عضو'
                                                : r.memberName,
                                            style:
                                                AppText.label(t, size: 14),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            r.planName.isEmpty
                                                ? 'عايز يشترك'
                                                : 'طلب ${r.planName}',
                                            style:
                                                AppText.meta(t, size: 13),
                                          ),
                                        ],
                                      ),
                                    ),
                                    AppButton(
                                      key: Key('open-request-${r.id}'),
                                      label: 'افتح اشتراك',
                                      expand: false,
                                      arrow: false,
                                      onPressed: () => _openFor(r),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                if (members == null)
                  Padding(
                    padding: const EdgeInsets.all(AppSpace.lg),
                    child: Text(
                      snap.hasError
                          ? 'مقدرناش نجيب الأعضاء دلوقتي.'
                          : 'بنجيب الأعضاء…',
                      style: AppText.body(t, size: 13),
                    ),
                  )
                else if (members.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.lg),
                    child: SurfaceCard(
                      child: Text(
                        'لسه مفيش حد فتح اشتراك هنا. امسح كود عضو وهو يوافق، '
                        'وهتلاقيه في القايمة دي.',
                        key: const Key('gym-members-empty'),
                        style: AppText.body(t, size: 13),
                      ),
                    ),
                  )
                else
                  for (final MembershipRecord m in members)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                          AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
                      child: SurfaceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    m.memberName.isEmpty
                                        ? 'عضو'
                                        : m.memberName,
                                    style: AppText.label(t, size: 14),
                                  ),
                                ),
                                Tag(
                                  label: m.status == 'شغال' && _daysLeft(m) > 0
                                      ? 'باقي ${_daysLeft(m)} يوم'
                                      : 'خلص',
                                  tone: m.status == 'شغال' && _daysLeft(m) > 0
                                      ? TagTone.action
                                      : TagTone.neutral,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${m.planName} · لحد ${fullDate(m.endsAt.toLocal())}',
                              style: AppText.meta(t, size: 13),
                            ),
                            const SizedBox(height: 10),
                            AppButton(
                              key: Key('gym-record-visit-${m.memberId}'),
                              label: 'سجّل دخول النهاردة',
                              tone: AppButtonTone.outline,
                              arrow: false,
                              onPressed: () => _recordVisit(m),
                            ),
                          ],
                        ),
                      ),
                    ),
                const SizedBox(height: AppSpace.md),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: Text('آخر الدخول', style: AppText.h2(t, size: 16)),
                ),
                const SizedBox(height: 8),
                FutureBuilder<List<VisitRecord>>(
                  future: _visits,
                  builder: (BuildContext context,
                      AsyncSnapshot<List<VisitRecord>> vs) {
                    final List<VisitRecord>? visits = vs.data;
                    if (visits == null) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: AppSpace.lg),
                        child: Text('بنجيب الدخول…',
                            style: AppText.body(t, size: 13)),
                      );
                    }
                    if (visits.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: AppSpace.lg),
                        child: Text(
                          'مفيش دخول متسجّل لسه.',
                          key: const Key('gym-visits-empty'),
                          style: AppText.body(t, size: 13),
                        ),
                      );
                    }
                    return Column(
                      children: <Widget>[
                        for (final VisitRecord v in visits.take(20))
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                                AppSpace.lg, 0, AppSpace.lg, 6),
                            child: Row(
                              children: <Widget>[
                                GymIcon(GymIcons.check,
                                    size: 14, color: t.action),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _nameFor(members ?? const <MembershipRecord>[], v.memberId),
                                    style: AppText.body(t, size: 13),
                                  ),
                                ),
                                Text(
                                  fullDate(v.at.toLocal()),
                                  style: AppText.meta(t, size: 12),
                                ),
                              ],
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: AppSpace.xxl),
              ],
            );
          },
        ),
      ),
    );
  }

  String _nameFor(List<MembershipRecord> members, String memberId) {
    for (final MembershipRecord m in members) {
      if (m.memberId == memberId) {
        return m.memberName.isEmpty ? 'عضو' : m.memberName;
      }
    }
    return 'عضو';
  }
}
