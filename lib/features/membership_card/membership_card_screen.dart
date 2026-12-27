import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/freeze_store.dart';
import '../../data/sync/sync_scope.dart';
import '../../models/coach_session.dart';
import '../../models/gym.dart';
import '../../models/member.dart';
import '../../models/member_subscription.dart';
import '../../models/membership.dart';
import '../../models/membership_freeze.dart';
import '../../models/visit.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../coaches/coach_profile_screen.dart';
import '../../widgets/app_field.dart';
import '../../data/ledger/member_ledger_repository.dart';
import '../../data/ledger/membership_requests_repository.dart';
import '../../data/ledger/purchase_code.dart';
import 'purchase_detail_screen.dart';
import 'subscription_terms.dart';
import '../../widgets/member_code_screen.dart';
import '../../widgets/qr_placeholder.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

/// "كارتي": the member card the customer shows at the door, plus where their
/// current membership stands.
class MembershipCardScreen extends StatefulWidget {
  const MembershipCardScreen({
    super.key,
    required this.api,
    required this.onOpenGym,
    this.ledger,
    this.memberId,
    this.requests,
  });

  final ApiClient api;
  final ValueChanged<String> onOpenGym;

  /// The membership the gym wrote when he paid there, read from the database.
  /// Null in a test or when nobody is signed in, and the card then shows only
  /// what the device knows.
  final MemberLedgerApi? ledger;
  final String? memberId;

  /// The requests he has sent to gyms. Null in a test, and when nobody is
  /// signed in.
  final MembershipRequestsApi? requests;

  @override
  State<MembershipCardScreen> createState() => _MembershipCardScreenState();
}

class _MembershipCardScreenState extends State<MembershipCardScreen> {
  late Future<HomeFeed> _feed = widget.api.homeFeed();

  /// Every period he has paid for. The card answers "do I have a membership
  /// now"; this is the record of what he bought, and it lives on the same
  /// screen so the two can never disagree.
  late Future<List<MemberSubscription>> _periods = _loadPeriods();

  /// The request he sent to a gym, if it is still waiting. A request is not a
  /// membership: the card says so rather than showing an empty card and leaving
  /// him wondering whether his tap did anything.
  Future<MembershipRequestRecord?>? get _pendingRequest {
    final MembershipRequestsApi? api = widget.requests;
    final String? uid = widget.memberId;
    if (api == null || uid == null || uid.isEmpty) {
      return null;
    }
    return api.newestForMember(uid);
  }

  /// What the gym opened for him, from the database, and the visits it recorded.
  Future<MembershipRecord?>? get _ledgerMembership {
    final MemberLedgerApi? ledger = widget.ledger;
    final String? uid = widget.memberId;
    if (ledger == null || uid == null || uid.isEmpty) {
      return null;
    }
    return ledger.membership(uid);
  }

  Future<List<VisitRecord>>? get _ledgerVisits {
    final MemberLedgerApi? ledger = widget.ledger;
    final String? uid = widget.memberId;
    if (ledger == null || uid == null || uid.isEmpty) {
      return null;
    }
    return ledger.visitsForMember(uid);
  }

  Future<List<MemberSubscription>> _loadPeriods() async {
    final Member member = await widget.api.currentMember();
    final List<MemberSubscription> list =
        await widget.api.memberSubscriptions(member.id);
    list.sort((MemberSubscription a, MemberSubscription b) =>
        b.startedAt.compareTo(a.startedAt));
    return list;
  }

  /// The gym's freeze offer, read once per gym. A gym that never saved one
  /// offers nothing, so the pause control does not exist for its members.
  final Map<String, Future<FreezePolicy>> _freeze =
      <String, Future<FreezePolicy>>{};

  Future<FreezePolicy> _freezeFor(String gymId) =>
      _freeze.putIfAbsent(gymId, () => FreezeStore().read(gymId));

  /// Ending is only on the table in the first day. After that the member has
  /// had the membership long enough that closing it is a conversation with the
  /// gym, not a link under a card.
  bool _canEnd(Membership m) => m.canEndAt(DateTime.now());

  /// When this session's check-in landed, so the card can say the door knows.
  DateTime? _checkedInAt;
  bool _checkingIn = false;

  Future<void> _checkIn(Membership m) async {
    setState(() => _checkingIn = true);
    final Gym? gym = await widget.api.gym(m.gymId);
    final Visit visit = await widget.api.checkIn(
      gymId: m.gymId,
      gymName: gym?.name ?? 'الجيم',
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _checkingIn = false;
      _checkedInAt = visit.startedAt;
    });
    SyncScope.maybeOf(context)?.markChanged('visits', visit.id);
    _reload();
  }

  void _reload() {
    setState(() {
      _periods = _loadPeriods();
      _feed = widget.api.homeFeed();
    });
  }

  Future<void> _resume(Membership m) async {
    await widget.api.resumeMembership(membershipId: m.id);
    if (mounted) {
      SyncScope.maybeOf(context)?.markChanged('memberships', m.id);
    }
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<HomeFeed>(
          future: _feed,
          builder: (BuildContext context, AsyncSnapshot<HomeFeed> snap) {
            final HomeFeed? feed = snap.data;
            if (feed == null) {
              if (snap.hasError) {
                return Center(
                  child: Text('مش قادرين نعرض الكارت', style: AppText.body(t)),
                );
              }
              return Center(
                child: CircularProgressIndicator(color: t.action),
              );
            }
            final Member member = feed.member;
            final Membership? membership = feed.membership;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
              children: <Widget>[
                Text('عضوياتي', style: AppText.title(t)),
                const SizedBox(height: 2),
                Text(
                  // The card is what the gym scans, but the scan alone opens
                  // nothing: he confirms on his own phone. Saying only the
                  // first half here made the screen contradict the card eight
                  // lines down, which said the code is not an entry pass.
                  'بتدخل بيه بعد ما تأكد على تليفونك',
                  style: AppText.meta(t, size: 13),
                ),
                // What the gym wrote when he paid there, and the visits it
                // recorded. These come from the database, so they are the same
                // on a new phone as on the one he signed up with.
                if (_ledgerMembership != null) ...<Widget>[
                  const SizedBox(height: 12),
                  GymMembershipCard(
                    membership: _ledgerMembership!,
                    visits: _ledgerVisits!,
                  ),
                ],
                const SizedBox(height: 14),
                _card(t, member),
                const SizedBox(height: 12),
                if (membership != null) _checkInBlock(t, membership),
                const SizedBox(height: 18),
                Text('الاشتراك الحالي', style: AppText.title(t, size: 17)),
                const SizedBox(height: 10),
                if (membership == null)
                  FutureBuilder<MembershipRequestRecord?>(
                    future: _pendingRequest,
                    builder: (BuildContext context,
                        AsyncSnapshot<MembershipRequestRecord?> rs) {
                      final MembershipRequestRecord? waiting = rs.data;
                      if (waiting != null) {
                        return SurfaceCard(
                          key: const Key('card-pending-request'),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text('طلبك وصل للجيم',
                                  style: AppText.label(t)),
                              const SizedBox(height: 4),
                              Text(
                                'طلبت ${waiting.planName} في '
                                '${waiting.gymName}. الاشتراك بيتفتح لما الجيم '
                                'يستلم الفلوس، وهتلاقيه هنا بعدها.',
                                style: AppText.meta(t),
                              ),
                            ],
                          ),
                        );
                      }
                      return SurfaceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text('مفيش اشتراك نشط', style: AppText.label(t)),
                            const SizedBox(height: 4),
                            Text(
                              'اختار جيم وخطة من الرئيسية وابدأ.',
                              style: AppText.meta(t),
                            ),
                          ],
                        ),
                      );
                    },
                  )
                else
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                membership.planName,
                                style: TextStyle(
                                  color: t.text,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Tag(
                              label: membership.status.label,
                              tone: membership.endsSoon
                                  ? TagTone.danger
                                  : TagTone.action,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        KeyValueRow(
                          label: 'بينتهي',
                          value: membership.endLabel,
                        ),
                        KeyValueRow(
                          label: 'فاضل',
                          value: daysLeftLabel(membership),
                        ),
                        KeyValueRow(
                          label: 'زيارات الشهر',
                          value: '${member.visitsThisMonth}',
                        ),
                        const SizedBox(height: 12),
                        _subscriptionCode(t, membership),
                        if (membership.frozen) ...<Widget>[
                          const SizedBox(height: 10),
                          Text(
                            'اشتراكك موقوف. الأيام المتبقية محفوظة وهترجع زي ما هي لما تستكمل.',
                            style: AppText.meta(t, size: 13),
                          ),
                        ],
                        const SizedBox(height: 12),
                        if (membership.frozen)
                          AppButton(
                            label: 'استكمل الاشتراك',
                            onPressed: () => _resume(membership),
                          )
                        else ...<Widget>[
                          // One filled action on the screen: the door. The
                          // renewal is the occasional one, so it is the
                          // outline, and it appears only in the last two days:
                          // before that it would offer to replace days he has
                          // already paid for.
                          if (membership.canRenew)
                            AppButton(
                              key: const Key('membership-renew'),
                              label: 'جدّد الاشتراك',
                              tone: AppButtonTone.outline,
                              onPressed: () =>
                                  widget.onOpenGym(membership.gymId),
                            ),
                          // The pause belongs to the gym: the control exists
                          // only when the gym offers one, and its own number
                          // is the ceiling.
                          FutureBuilder<FreezePolicy>(
                            future: _freezeFor(membership.gymId),
                            builder: (BuildContext context,
                                AsyncSnapshot<FreezePolicy> snap) {
                              final FreezePolicy? policy = snap.data;
                              if (policy == null || !policy.offered) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: AppButton(
                                  key: const Key('membership-pause'),
                                  label: policy.label,
                                  tone: AppButtonTone.outline,
                                  onPressed: () =>
                                      _pause(membership, policy),
                                ),
                              );
                            },
                          ),
                          if (_canEnd(membership))
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              // Ending throws away the days he paid for, so it
                              // is a small grey link in the first day, not a
                              // button in the column of actions.
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: InkWell(
                                  key: const Key('membership-end-link'),
                                  onTap: () => _end(membership),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 6),
                                    child: Text(
                                      'إلغاء الاشتراك',
                                      style: AppText.meta(t, size: 13).copyWith(
                                        color: t.textMuted,
                                        decoration: TextDecoration.underline,
                                        decorationColor: t.textMuted,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                const SizedBox(height: 18),
                Text('اللي اشتريته', style: AppText.title(t, size: 17)),
                const SizedBox(height: 10),
                FutureBuilder<List<MemberSubscription>>(
                  future: _periods,
                  builder: (BuildContext context,
                      AsyncSnapshot<List<MemberSubscription>> snap) {
                    final List<MemberSubscription>? periods = snap.data;
                    if (periods == null) {
                      return const SizedBox.shrink();
                    }
                    if (periods.isEmpty) {
                      return SurfaceCard(
                        child: Text(
                          // The list is everything he bought, not only gym
                          // memberships, so the empty sentence says that.
                          'لسه مفيش حاجة اشتريتها على الحساب ده.',
                          style: AppText.meta(t),
                        ),
                      );
                    }
                    return Column(
                      children: <Widget>[
                        for (final MemberSubscription s in periods)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: SurfaceCard(
                              key: Key('period-${s.gymId}-${s.startedAt.year}-'
                                  '${s.startedAt.month}-${s.startedAt.day}'),
                              // A purchase opens to itself: what it is, from
                              // whom, from when to when, what is left, and its
                              // own code. A row that opens to nothing is the
                              // same fault as a button that leads nowhere.
                              onTap: () => _openPurchase(s),
                              child: Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(s.gymName,
                                            style: AppText.label(t, size: 14)),
                                        const SizedBox(height: 3),
                                        Text(
                                          '${shortDate(s.startedAt)} — '
                                          '${shortDate(s.endsOn)}',
                                          style: AppText.meta(t, size: 13),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Tag(
                                    // A period is running until the end of
                                    // its last usable day, which is the same
                                    // date the row prints.
                                    label: s.canceledAt != null
                                        ? 'ملغي'
                                        : (s.endsOn
                                                    .add(const Duration(days: 1))
                                                    .isAfter(DateTime.now())
                                            ? 'شغال'
                                            : 'خلص'),
                                    tone: s.canceledAt != null
                                        ? TagTone.danger
                                        : (s.endsOn
                                                    .add(const Duration(days: 1))
                                                    .isAfter(DateTime.now())
                                            ? TagTone.action
                                            : TagTone.neutral),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),

                if (feed.recentVisit != null) ...<Widget>[
                  const SizedBox(height: 18),
                  Text('آخر زيارة', style: AppText.title(t, size: 17)),
                  const SizedBox(height: 10),
                  SurfaceCard(
                    child: Row(
                      children: <Widget>[
                        GymIcon(GymIcons.steps, size: 18, color: t.textMuted),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${feed.recentVisit!.gymName} · ${feed.recentVisit!.timeLabel}',
                            style: AppText.body(t, size: 14),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  /// Pauses the membership for a length the gym allows. The days come back on
  /// the end date, so the pause never costs him paid time.
  Future<void> _pause(Membership m, FreezePolicy policy) async {
    final AppTokens t = TokensScope.of(context);
    final int? days = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: t.surface,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
      ),
      builder: (BuildContext sheet) => FreezeDaysSheet(policy: policy),
    );
    if (days == null) {
      return;
    }
    await widget.api.holdMembership(
      membershipId: m.id,
      start: DateTime.now(),
      days: days,
    );
    if (mounted) {
      SyncScope.maybeOf(context)?.markChanged('memberships', m.id);
    }
    _reload();
  }

  /// Ending is destructive and is not the filled button. It says what actually
  /// happens: the days left are gone, and money is the gym's policy, not ours.
  Future<void> _openPurchase(MemberSubscription period) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => PurchaseDetailScreen(
          period: period,
          // The window is a rule on the purchase, not a state of the button:
          // inside the first day it can be ended, after it the control is not
          // there at all.
          onCancel: canCancelPurchase(period, DateTime.now())
              ? () => _cancelPurchase(period)
              : null,
        ),
      ),
    );
  }

  Future<void> _cancelPurchase(MemberSubscription period) async {
    await widget.api.cancelPurchase(
      gymId: period.gymId,
      startedAt: period.startedAt,
    );
    if (!mounted) {
      return;
    }
    SyncScope.maybeOf(context)?.markChanged('memberships', period.gymId);
    _reload();
  }

  Future<void> _end(Membership m) async {
    final AppTokens t = TokensScope.of(context);
    final Gym? gym = await widget.api.gym(m.gymId);
    if (!mounted) return;
    final CancellationPolicy policy =
        gym?.cancellation ?? CancellationPolicy.standard;
    final bool? sure = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: t.surface,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
      ),
      builder: (BuildContext sheet) =>
          EndMembershipSheet(membership: m, policy: policy),
    );
    if (sure != true) {
      return;
    }
    await widget.api.endMembership(membershipId: m.id);
    if (mounted) {
      SyncScope.maybeOf(context)?.markChanged('memberships', m.id);
      _reload();
    }
  }

  /// The door. The card above carries the code the gym reads; this says what
  /// happens when it is read, and stands in for the scanner until there is one.
  Widget _checkInBlock(AppTokens t, Membership m) {
    final DateTime? at = _checkedInAt;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              GymIcon(GymIcons.steps, size: 18, color: t.action),
              const SizedBox(width: 10),
              Expanded(
                child: Text('الحضور', style: AppText.label(t, size: 14)),
              ),
              if (at != null)
                Tag(label: 'اتسجل', tone: TagTone.action)
              else if (m.frozen)
                Tag(label: 'موقوف', tone: TagTone.neutral),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            at == null
                // Nothing records attendance on its own: the gym's scan asks
                // him on his phone and the desk writes the visit after he
                // answers. The old line said it recorded itself and then
                // offered a button to record it, which is two answers to one
                // question.
                ? 'الجيم بيمسح كود الكارت اللي فوق عند الباب، والحضور بيتسجل '
                    'بعد ما تأكد على تليفونك.'
                : 'اتسجل حضورك النهاردة ${clockTime(at)}، والجيم شافك في عدّاد الحضور.',
            style: AppText.meta(t, size: 13),
          ),
          if (at == null) ...<Widget>[
            const SizedBox(height: 12),
            // The door is the normal path, so this is the second choice and
            // looks like one. It is not a demo: the visit it writes is the
            // same row the desk sees, and it exists for the morning the
            // reader at the door is not working.
            AppButton(
              label: 'سجّل حضورك من هنا',
              tone: AppButtonTone.outline,
              arrow: false,
              busy: _checkingIn,
              onPressed: m.frozen || _checkingIn ? null : () => _checkIn(m),
            ),
            const SizedBox(height: 6),
            Text(
              'لو القارئ اللي عند الباب مش شغال، سجّله وهيوصل للجيم.',
              style: AppText.meta(t, size: 12),
            ),
          ],
        ],
      ),
    );
  }

  /// The code that names this subscription, on the subscription itself.
  ///
  /// One code per relationship: the gym subscription, the coach, the
  /// nutritionist, each with its own. It is a name for the purchase, not a key
  /// — a picture of it opens nothing — so it is text, not a QR: the only code
  /// on this screen that a door reads is the one on the card.
  Widget _subscriptionCode(AppTokens t, Membership membership) {
    return FutureBuilder<List<MemberSubscription>>(
      future: _periods,
      builder: (BuildContext context, AsyncSnapshot<List<MemberSubscription>> snap) {
        final List<MemberSubscription>? rows = snap.data;
        if (rows == null) {
          return const SizedBox.shrink();
        }
        MemberSubscription? period;
        for (final MemberSubscription r in rows) {
          if (r.gymId == membership.gymId && !r.canceled) {
            period = r;
          }
        }
        if (period == null) {
          return const SizedBox.shrink();
        }
        final String code = purchaseCodeFor(period);
        // One code on this screen, not two. The card's code above is the one
        // the desk reads; this is the purchase's reference number, and a
        // second QR next to the first only raised the question of which one
        // the door wanted. Nothing scans this, so it is shown as what it is.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('رقم الاشتراك', style: AppText.meta(t, size: 13)),
            const SizedBox(height: 2),
            SelectableText(
              code,
              key: const Key('subscription-code'),
              style: AppText.label(t, size: 14),
            ),
            const SizedBox(height: 2),
            Text(
              'مرجع الاشتراك، بيتكتب لو محتاج تسأل عنه. مش كود بيتقرأ عند الباب.',
              style: AppText.meta(t, size: 12),
            ),
          ],
        );
      },
    );
  }

  Widget _card(AppTokens t, Member member) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: AppRadius.cardAll,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: t.bannerGradient,
        ),
        border: Border.all(color: t.bannerBorder),
      ),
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
                      'GYMREACH',
                      style: TextStyle(
                        color: t.accent,
                        fontSize: 11,
                        letterSpacing: 3,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      member.name,
                      // Two lines at most, then a clean cut. A long name used
                      // to push the card's layout and break in the middle of
                      // a word; a name that no longer fits is shortened, never
                      // split.
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      softWrap: true,
                      style: TextStyle(
                        color: t.onBanner,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      member.memberCode,
                      style: TextStyle(
                        color: t.onBannerMuted,
                        fontSize: 13,
                        letterSpacing: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              // The code, and a way to fill the screen with it. The frame is
              // white because the symbol is dark on white: a code drawn light
              // on the card's navy is a code no reader takes.
              GestureDetector(
                key: const Key('card-code-open'),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext _) => MemberCodeScreen(
                        code: member.memberCode,
                        name: member.name,
                      ),
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.all(6),
                  color: Colors.white,
                  child: QrPlaceholder(
                    data: member.memberCode,
                    size: 84,
                  ),
                ),
              ),
            ],
          ),
          // The line that says this code is not an access pass sits under the
          // card instead of under the code: at 13 it is wider than the code and
          // pushed the card past its own edge.
          const SizedBox(height: 8),
          Text(
            // The same claim as the line under the header, said about the
            // code: a picture of it is not a pass, because entry needs his
            // own confirmation.
            'تجريبي · صورة الكود مش تصريح دخول',
            style: AppText.meta(t, size: 12).copyWith(color: t.onBannerMuted),
          ),
          const SizedBox(height: 16),
          Text(
            'عضو من ${fullDate(member.joinedAt)}',
            style: TextStyle(color: t.onBannerMuted, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

/// The confirm step for ending a subscription: what happens to the days that
/// are left, and that the money is the gym's call. The safe exit is the filled
/// action; ending is the danger tone, set apart from it.
class EndMembershipSheet extends StatelessWidget {
  const EndMembershipSheet({
    super.key,
    required this.membership,
    this.policy = CancellationPolicy.standard,
  });

  final Membership membership;

  /// The gym's own money rules, so this sentence is the gym's answer rather
  /// than a constant. AWAITING THE USER'S DECISION on what ending does to the
  /// remaining days and the money; the default below stands until he answers.
  final CancellationPolicy policy;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('تنهي الاشتراك؟', style: AppText.title(t, size: 19)),
          const SizedBox(height: 8),
          Text(
            policy.refundOnEnd
                ? 'الاشتراك هيتقفل النهاردة، والجيم بيرجّع الجزء اللي وصله عن '
                    'الـ${membership.daysLeft} يوم الباقيين، ناقص عمولة المنصة '
                    'ومصاريف الدفع.'
                : 'الاشتراك هيتقفل النهاردة، و${membership.daysLeft} يوم '
                    'فاضلين مش هتستخدمهم ومش هيرجعوا. الفلوس مش بترجع من '
                    'التطبيق، والاسترداد بيرجع لسياسة الجيم.',
            style: AppText.meta(t, size: 13),
          ),
          const SizedBox(height: 16),
          AppButton(
            label: 'لا، سيبه زي ما هو',
            onPressed: () => Navigator.of(context).pop(false),
          ),
          const SizedBox(height: 10),
          AppButton(
            label: 'أيوه، اقفله',
            tone: AppButtonTone.destructive,
            arrow: false,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
  }
}

/// Choosing how long the pause runs. The gym's own number is the ceiling, and
/// the policy that decides whether the control exists also decides what it
/// refuses, so the two can never disagree.
class FreezeDaysSheet extends StatefulWidget {
  const FreezeDaysSheet({super.key, required this.policy});

  final FreezePolicy policy;

  @override
  State<FreezeDaysSheet> createState() => _FreezeDaysSheetState();
}

class _FreezeDaysSheetState extends State<FreezeDaysSheet> {
  final TextEditingController _days = TextEditingController();
  String? _message;

  @override
  void dispose() {
    _days.dispose();
    super.dispose();
  }

  void _submit() {
    final int? days = int.tryParse(_days.text.trim());
    final String? problem = widget.policy.reject(days);
    if (problem != null) {
      setState(() => _message = problem);
      return;
    }
    Navigator.of(context).pop(days);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 26),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('تجميد العضوية', style: AppText.title(t, size: 19)),
          const SizedBox(height: 8),
          Text(
            'الجيم بيسمح بتجميد لحد ${widget.policy.maxDays} يوم. '
            'الأيام اللي بتوقفها بتترحّل لآخر الاشتراك، ومش بتضيع.',
            style: AppText.meta(t, size: 13),
          ),
          const SizedBox(height: 14),
          AppTextField(
            key: const Key('freeze-days-field'),
            controller: _days,
            label: 'عدد الأيام',
            hint: 'من 1 لـ ${widget.policy.maxDays}',
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            onChanged: (_) {
              if (_message != null) {
                setState(() => _message = null);
              }
            },
          ),
          if (_message != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(_message!, style: AppText.meta(t, size: 13)),
          ],
          const SizedBox(height: 16),
          AppButton(
            key: const Key('freeze-confirm'),
            label: 'أجّل العضوية',
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}


/// The membership the gym opened for him, and the visits behind it.
class GymMembershipCard extends StatelessWidget {
  const GymMembershipCard({
    super.key,
    required this.membership,
    required this.visits,
  });

  final Future<MembershipRecord?> membership;
  final Future<List<VisitRecord>> visits;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return FutureBuilder<MembershipRecord?>(
      future: membership,
      builder: (BuildContext context, AsyncSnapshot<MembershipRecord?> snap) {
        final MembershipRecord? m = snap.data;
        if (m == null) {
          return const SizedBox.shrink();
        }
        return SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      m.gymName.isEmpty ? 'اشتراكك' : m.gymName,
                      style: AppText.label(t, size: 14),
                    ),
                  ),
                  Tag(
                    label: m.active ? 'شغال' : 'خلص',
                    tone: m.active ? TagTone.action : TagTone.neutral,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${m.planName} · لحد ${fullDate(m.endsAt.toLocal())}',
                key: const Key('card-gym-membership'),
                style: AppText.meta(t, size: 13),
              ),
              const SizedBox(height: 8),
              FutureBuilder<List<VisitRecord>>(
                future: visits,
                builder: (BuildContext context,
                    AsyncSnapshot<List<VisitRecord>> vs) {
                  final List<VisitRecord>? rows = vs.data;
                  if (rows == null || rows.isEmpty) {
                    return Text(
                      'مفيش دخول متسجّل لسه.',
                      key: const Key('card-visits-empty'),
                      style: AppText.meta(t, size: 12),
                    );
                  }
                  return Text(
                    'آخر دخول: ${fullDate(rows.first.at.toLocal())}',
                    key: const Key('card-last-visit'),
                    style: AppText.meta(t, size: 13),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
