import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/booking.dart';
import '../../models/gym.dart';
import '../../models/member.dart';
import '../../models/plan.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';
import '../payment/payment_screen.dart';

/// The booking journey: plan, branch, start date, review. Payment is the next
/// screen, so the member sees the whole order before any money is mentioned.
class BookingFlowScreen extends StatefulWidget {
  const BookingFlowScreen({
    super.key,
    required this.api,
    required this.gymId,
    this.planId,
    this.branchId,
    this.initialStep = 0,
  });

  final ApiClient api;
  final String gymId;

  /// Preselected when the member came from the plans screen.
  final String? planId;

  /// Preselected when the member came from a branch on the gym profile.
  final String? branchId;

  /// Which step to open on. Only the design preview harness sets this; the app
  /// always starts at 0, so a member always begins at the first step.
  final int initialStep;

  @override
  State<BookingFlowScreen> createState() => _BookingFlowScreenState();
}

class _BookingData {
  const _BookingData({
    required this.profile,
    required this.offers,
    required this.member,
  });

  final GymProfile profile;
  final List<PlanOffer> offers;

  /// Who is subscribing, for the one question this screen asks of him: does he
  /// have a gym of his own yet.
  final Member member;
}

class _BookingFlowScreenState extends State<BookingFlowScreen> {
  static const List<String> _stepLabels = <String>[
    'الخطة',
    'الفرع',
    'المراجعة',
  ];

  late Future<_BookingData> _data = _load();
  late Future<List<StartDateOption>> _dates = _loadDates();

  late int _step = widget.initialStep.clamp(0, _stepLabels.length - 1);
  String? _planId;
  String? _branchId;
  DateTime? _start;

  @override
  void initState() {
    super.initState();
    _planId = widget.planId;
    _branchId = widget.branchId;
  }

  Future<_BookingData> _load() async {
    final List<Object> results = await Future.wait(<Future<Object>>[
      widget.api.gymProfile(widget.gymId),
      widget.api.planOffers(widget.gymId),
      widget.api.currentMember(),
    ]);
    return _BookingData(
      profile: results[0] as GymProfile,
      offers: results[1] as List<PlanOffer>,
      member: results[2] as Member,
    );
  }

  Future<List<StartDateOption>> _loadDates() {
    return widget.api.startDates(
      gymId: widget.gymId,
      branchId: _branchId ?? '',
      planId: _planId ?? '',
    );
  }

  PlanOffer? _offer(List<PlanOffer> offers) {
    for (final PlanOffer offer in offers) {
      if (offer.plan.id == _planId) {
        return offer;
      }
    }
    return null;
  }

  GymBranch? _branch(List<GymBranch> branches) {
    for (final GymBranch branch in branches) {
      if (branch.id == _branchId) {
        return branch;
      }
    }
    return null;
  }

  bool get _canAdvance {
    switch (_step) {
      case 0:
        return _planId != null;
      case 1:
        return _branchId != null;
      case 2:
        // The date step is gone: ordinary membership starts on confirmation.
        return true;
      default:
        return true;
    }
  }

  void _next(_BookingData data) {
    if (_step == 1) {
      // No start date to pick: the membership runs from the moment it is
      // confirmed, and classes are booked separately when the gym has them.
      setState(() {
        _step = 2;
      });
      return;
    }
    if (_step < 2) {
      setState(() {
        _step++;
      });
      return;
    }
    final PlanOffer? offer = _offer(data.offers);
    final GymBranch? branch = _branch(data.profile.branches);
    if (offer == null || branch == null) {
      return;
    }
    final DateTime now = DateTime.now();
    final DateTime start = DateTime(now.year, now.month, now.day);
    final BookingDraft draft = BookingDraft(
      gymId: data.profile.gym.id,
      gymName: data.profile.gym.name,
      branchId: branch.id,
      branchName: branch.name,
      planId: offer.plan.id,
      planName: offer.plan.name,
      planPeriod: offer.plan.durationLabel,
      startDate: start,
      endsAt: start.add(Duration(days: offer.plan.days)),
      amount: offer.price,
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            PaymentScreen(api: widget.api, draft: draft),
      ),
    );
  }

  void _back() {
    if (_step == 0) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() {
      _step--;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<_BookingData>(
          future: _data,
          builder: (BuildContext context, AsyncSnapshot<_BookingData> snap) {
            final _BookingData? data = snap.data;
            if (data == null) {
              if (snap.hasError) {
                return Center(
                  child: Text('مش قادرين نبدأ الاشتراك دلوقتي',
                      style: AppText.body(t)),
                );
              }
              return Center(
                child: CircularProgressIndicator(color: t.action),
              );
            }
            return Column(
              children: <Widget>[
                ScreenHeader(
                  title: 'اشترك في الجيم',
                  subtitle: data.profile.gym.name,
                ),
                _stepBar(t),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    children: <Widget>[
                      _stepBody(t, data),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
      bottomNavigationBar: FutureBuilder<_BookingData>(
        future: _data,
        builder: (BuildContext context, AsyncSnapshot<_BookingData> snap) {
          final _BookingData? data = snap.data;
          if (data == null) {
            return const SizedBox.shrink();
          }
          final PlanOffer? offer = _offer(data.offers);
          final String nextLabel = _step == 2 && offer != null
              ? 'كمل للدفع · ${egp(offer.price)}'
              : 'التالي';
          return Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            decoration: BoxDecoration(
              color: t.background,
              border: Border(top: BorderSide(color: t.border)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: <Widget>[
                  if (_step > 0) ...<Widget>[
                    Expanded(
                      child: AppButton(
                        label: 'رجوع',
                        // Going back is never the emphasised action: gold is
                        // for the one action the screen wants you to take.
                        tone: AppButtonTone.ghost,
                        arrow: false,
                        onPressed: _back,
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    flex: 2,
                    child: AppButton(
                      label: nextLabel,
                      onPressed: _canAdvance ? () => _next(data) : null,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _stepBar(AppTokens t) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Row(
        children: List<Widget>.generate(_stepLabels.length, (int i) {
          final bool done = i < _step;
          final bool active = i == _step;
          final Color color = active || done ? t.action : t.textMuted;
          return Expanded(
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                end: i == _stepLabels.length - 1 ? 0 : 8,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    height: 3,
                    color: active || done ? t.action : t.border,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: <Widget>[
                      if (done)
                        GymIcon(GymIcons.check,
                            size: 12, color: color, strokeWidth: 2.4)
                      else
                        Text(
                          '${i + 1}',
                          style: TextStyle(
                            color: color,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          _stepLabels[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: color,
                            fontSize: 11,
                            fontWeight:
                                active ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _stepBody(AppTokens t, _BookingData data) {
    switch (_step) {
      case 0:
        return _planStep(t, data);
      case 1:
        return _branchStep(t, data);
      default:
        return _reviewStep(t, data);
    }
  }

  Widget _planStep(AppTokens t, _BookingData data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('اختار الخطة', style: AppText.title(t, size: 18)),
        const SizedBox(height: 4),
        Text('تقدر تغيّرها في أي وقت قبل الدفع.', style: AppText.meta(t)),
        const SizedBox(height: 12),
        for (final PlanOffer offer in data.offers)
          SurfaceCard(
            margin: const EdgeInsets.only(bottom: 10),
            highlighted: offer.plan.id == _planId,
            onTap: () => setState(() => _planId = offer.plan.id),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        offer.plan.name,
                        style: TextStyle(
                          color: t.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (offer.badge.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Tag(label: offer.badge, tone: TagTone.accent),
                        ),
                      const SizedBox(height: 3),
                      Text(offer.note, style: AppText.meta(t, size: 13)),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  egp(offer.price),
                  style: TextStyle(
                    color: t.text,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                GymIcon(
                  offer.plan.id == _planId ? GymIcons.radioOn : GymIcons.radio,
                  size: 18,
                  color: offer.plan.id == _planId ? t.action : t.textMuted,
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _branchStep(AppTokens t, _BookingData data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('اختار الفرع', style: AppText.title(t, size: 18)),
        const SizedBox(height: 4),
        Text('الاشتراك بيتعمل على فرع واحد.', style: AppText.meta(t)),
        const SizedBox(height: 12),
        for (final GymBranch branch in data.profile.branches)
          SurfaceCard(
            margin: const EdgeInsets.only(bottom: 10),
            highlighted: branch.id == _branchId,
            onTap: () {
              setState(() {
                _branchId = branch.id;
                _dates = _loadDates();
              });
            },
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        branch.name,
                        style: TextStyle(
                          color: t.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(branch.address, style: AppText.meta(t, size: 13)),
                      const SizedBox(height: 6),
                      Text(
                        '${branch.hoursLabel} · ${branch.distanceLabel}',
                        style: AppText.meta(t, size: 13),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                GymIcon(
                  branch.id == _branchId ? GymIcons.radioOn : GymIcons.radio,
                  size: 18,
                  color: branch.id == _branchId ? t.action : t.textMuted,
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _dateStep(AppTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('يوم البداية', style: AppText.title(t, size: 18)),
        const SizedBox(height: 4),
        Text('الاشتراك بيبدأ من اليوم اللي تختاره.', style: AppText.meta(t)),
        const SizedBox(height: 12),
        FutureBuilder<List<StartDateOption>>(
          future: _dates,
          builder: (
            BuildContext context,
            AsyncSnapshot<List<StartDateOption>> snap,
          ) {
            final List<StartDateOption>? options = snap.data;
            if (options == null) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: CircularProgressIndicator(color: t.action),
                ),
              );
            }
            final double width =
                (MediaQuery.of(context).size.width - 32 - 16) / 3;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final StartDateOption option in options)
                  SizedBox(
                    width: width,
                    child: InkWell(
                      borderRadius: AppRadius.cardAll,
                      onTap: () => setState(() => _start = option.date),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: _start != null &&
                                  _start!.day == option.date.day &&
                                  _start!.month == option.date.month
                              ? t.actionSoft
                              : t.card,
                          borderRadius: AppRadius.cardAll,
                          border: Border.all(
                            color: _start != null &&
                                    _start!.day == option.date.day &&
                                    _start!.month == option.date.month
                                ? t.action
                                : t.border,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              relativeDay(option.date),
                              style: TextStyle(
                                color: t.text,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              dayMonth(option.date),
                              style: AppText.meta(t, size: 13),
                            ),
                            const SizedBox(height: 4),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _reviewStep(AppTokens t, _BookingData data) {
    final PlanOffer? offer = _offer(data.offers);
    final GymBranch? branch = _branch(data.profile.branches);
    if (offer == null || branch == null) {
      return Text('ناقص اختيار', style: AppText.body(t));
    }
    // The membership runs from the day it is confirmed, so the review shows
    // today as the start and there is no date to pick.
    final DateTime today = DateTime.now();
    final DateTime start = DateTime(today.year, today.month, today.day);
    final DateTime end = start.add(Duration(days: offer.plan.days));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('راجع الاشتراك', style: AppText.title(t, size: 18)),
        const SizedBox(height: 4),
        Text('لسه مفيش دفع. الخطوة الجاية هي الدفع.', style: AppText.meta(t)),
        const SizedBox(height: 12),
        SurfaceCard(
          child: Column(
            children: <Widget>[
              KeyValueRow(label: 'الجيم', value: data.profile.gym.name),
              KeyValueRow(label: 'الفرع', value: branch.name),
              KeyValueRow(
                label: 'الخطة',
                value: '${offer.plan.name} · ${offer.plan.durationLabel}',
              ),
              KeyValueRow(label: 'يبدأ', value: fullDate(start)),
              KeyValueRow(
                label: 'ينتهي',
                value: fullDate(lastUsableDay(end)),
              ),
              const Divider(height: 22),
              KeyValueRow(
                label: 'الإجمالي',
                value: egp(offer.price),
                emphasise: true,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
