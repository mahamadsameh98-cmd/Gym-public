import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/api_client.dart';
import '../../data/gym_coupon_store.dart';
import '../../models/gym_coupon.dart';
import '../../data/demo_flags.dart';
import '../../data/ledger/membership_requests_repository.dart';
import '../../models/booking.dart';
import '../../models/member.dart';
import '../../models/money.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../confirmation/confirmation_screen.dart';

/// The step before the booking: what he is buying, from when, and that he
/// pays at the desk.
///
/// The member pays at the gym, so this screen takes no money and asks for no
/// card. It records which plan, from when, and hands him the booking: the gym
/// takes the cash or runs its own machine. There is no «ادفع» button here that
/// charges nothing, because a member who thinks he has paid is worse off than
/// one who knows he pays at the desk.
class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key, required this.api, required this.draft});

  final ApiClient api;
  final BookingDraft draft;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  PaymentMethod _method = PaymentMethod.atGym;
  bool _busy = false;

  /// The gym's discount code, once it has been checked against that gym's own
  /// codes. Null until then, and null again if the code turns out to be spent.
  final GymCouponStore _coupons = GymCouponStore();
  final TextEditingController _codeController = TextEditingController();
  GymCoupon? _coupon;
  int _discount = 0;
  String? _couponNote;

  int get _total => widget.draft.amount - _discount;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  /// A code applies only if this gym wrote it and it has uses left. The gym is
  /// the draft's gym, so a code from another gym is simply not found.
  Future<void> _applyCoupon() async {
    final String typed = normalizeCouponCode(_codeController.text);
    if (typed.isEmpty) {
      setState(() {
        _coupon = null;
        _discount = 0;
        _couponNote = 'اكتب الكود الأول.';
      });
      return;
    }
    final GymCoupon? found = await _coupons.find(widget.draft.gymId, typed);
    if (!mounted) {
      return;
    }
    if (found == null) {
      setState(() {
        _coupon = null;
        _discount = 0;
        _couponNote = 'الكود ده مش متسجل للجيم ده.';
      });
      return;
    }
    if (found.isSpent) {
      setState(() {
        _coupon = null;
        _discount = 0;
        _couponNote = 'الكود ده خلص عدد استخداماته.';
      });
      return;
    }
    final int off = found.discountFor(widget.draft.amount);
    setState(() {
      _coupon = found;
      _discount = off;
      _couponNote = 'الخصم ${found.percentFor(widget.draft.amount)}% · ${egp(off)}';
    });
  }

  /// The commission the owner set, read once for this checkout so the figures
  /// the member sees are the ones the owner chose.
  late final Future<PlatformFees> _feesFuture = _loadFees();

  Future<PlatformFees> _loadFees() => widget.api.platformFees();

  Future<void> _confirm() async {
    setState(() => _busy = true);
    const String last4 = '';
    try {
      // No split and no receipt: nothing is charged here. The booking carries
      // the method the member chose, which is the gym's desk.
      const MoneySplit? split = null;
      final Booking booking = await widget.api.createBooking(
        widget.draft.toRequest(
          method: _method,
          cardLast4: last4,
          split: split,
          discountEgp: _discount,
          couponCode: _coupon?.code ?? '',
        ),
      );
      if (!mounted) {
        return;
      }
      // The code is spent only once the subscription exists: a booking that
      // failed must not eat one of its uses.
      if (_coupon != null) {
        await _coupons.consume(widget.draft.gymId, _coupon!.id);
      }
      if (!mounted) {
        return;
      }
      // He pays at the desk, so this is a request, not a sale: the gym sees it
      // in its own list and opens the membership when the money is in hand.
      // One record, written by the gym and read by both sides.
      await _askTheGym();
      if (!mounted) {
        return;
      }
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (BuildContext context) =>
              ConfirmationScreen(booking: booking),
        ),
      );
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('الاشتراك متمّش، جرّب تاني')),
      );
    }
  }

  @override
  /// Tells the gym he wants to join. A failure here does not block the
  /// booking: he is still going to the desk, and the gym can open the
  /// membership from his code there.
  Future<void> _askTheGym() async {
    final MembershipRequestsApi? requests = MembershipRequestsRepository.tryForApp();
    if (requests == null) {
      return;
    }
    try {
      final Member member = await widget.api.currentMember();
      await requests.request(MembershipRequestRecord(
        id: '',
        memberId: member.id,
        memberName: member.name,
        gymId: widget.draft.gymId,
        gymName: widget.draft.gymName,
        planName: widget.draft.planName,
        createdAt: DateTime.now().toUtc(),
      ));
    } catch (_) {
      // Nothing to say to him here: the confirmation screen is about the plan
      // he chose, and the desk can open the membership without this record.
    }
  }

  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final BookingDraft draft = widget.draft;
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            const ScreenHeader(
              title: 'الدفع',
              subtitle: 'خطوة أخيرة قبل تأكيد الاشتراك',
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: t.tintAlt,
                  borderRadius: AppRadius.cardAll,
                  border: Border.all(color: t.bannerBorder),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    GymIcon(GymIcons.flask, size: 18, color: t.stripText),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'دفع تجريبي',
                            style: TextStyle(
                              color: t.stripText,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'مفيش فلوس بتتحول ولا كارت بيتحفظ. ده عرض لشكل الدفع في المرحلة اللي جاية.',
                            style: AppText.meta(t, size: 13),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SectionHeader(title: 'ملخص الاشتراك'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SurfaceCard(
                child: Column(
                  children: <Widget>[
                    KeyValueRow(label: 'الجيم', value: draft.gymName),
                    KeyValueRow(label: 'الفرع', value: draft.branchName),
                    KeyValueRow(
                      label: 'الخطة',
                      value: '${draft.planName} · ${draft.planPeriod}',
                    ),
                    KeyValueRow(
                      label: 'من',
                      value: fullDate(draft.startDate),
                    ),
                    KeyValueRow(
                      label: 'لحد',
                      value: fullDate(draft.endsOn),
                    ),
                    const Divider(height: 22),
                    if (_discount > 0) ...<Widget>[
                      KeyValueRow(
                        label: 'سعر الخطة',
                        value: egp(draft.amount),
                      ),
                      KeyValueRow(
                        label: 'خصم ${_coupon?.code ?? ''}',
                        value: '- ${egp(_discount)}',
                      ),
                    ],
                    KeyValueRow(
                      label: 'الإجمالي',
                      value: egp(_total),
                      emphasise: true,
                    ),
                    // What the platform takes and what reaches the gym, from
                    // the commission the owner set. Hidden from the buyer by
                    // default: whether the member sees the platform's cut is
                    // the owner's call, and the charge is the same either way.
                    if (memberFeeBreakdown)
                      FutureBuilder<PlatformFees>(
                      future: _feesFuture,
                      builder: (BuildContext context,
                          AsyncSnapshot<PlatformFees> feeSnap) {
                        final PlatformFees? fees = feeSnap.data;
                        if (fees == null || !fees.printable) {
                          return const SizedBox.shrink();
                        }
                        final MoneySplit split =
                            MoneySplit.of(_total, fees: fees);
                        return Column(
                          children: <Widget>[
                            KeyValueRow(
                              label: 'منها عمولة المنصة',
                              value: egp(split.commission),
                              ltr: false,
                            ),
                            KeyValueRow(
                              label: 'الباقي للجيم',
                              value: egp(split.providerShare),
                            ),
                            if (fees.illustrative)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  'العمولة دي مثال توضيحي، وصاحب المنصة هو اللي بيحددها.',
                                  key: const Key('fee-illustrative-note'),
                                  style: AppText.meta(t, size: 13),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('كود خصم', style: AppText.h2(t, size: 16)),
                    const SizedBox(height: 6),
                    Text(
                      'لو الجيم عمل كود خصم، اكتبه هنا وهيتخصم من سعر الخطة '
                      'على طول.',
                      style: AppText.caption(t, size: 13),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    AppTextField(
                      key: const Key('coupon-input'),
                      controller: _codeController,
                      label: 'الكود',
                      textDirection: TextDirection.ltr,
                      textCapitalization: TextCapitalization.characters,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
                        LengthLimitingTextInputFormatter(12),
                      ],
                    ),
                    const SizedBox(height: AppSpace.sm),
                    AppButton(
                      key: const Key('coupon-apply'),
                      label: 'طبّق الكود',
                      tone: AppButtonTone.outline,
                      onPressed: _busy ? null : _applyCoupon,
                    ),
                    if (_couponNote != null) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(_couponNote!,
                          key: const Key('coupon-note'),
                          style: AppText.caption(t, size: 13)),
                    ],
                  ],
                ),
              ),
            ),
            const SectionHeader(title: 'طريقة الدفع'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: <Widget>[
                  // Paying at the gym is the only method, because it is the
                  // only one that moves money. The card form that used to sit
                  // above it charged a test seam: it took a card number and
                  // told the member he had paid, and nothing was ever charged.
                  _methodCard(
                    t,
                    method: PaymentMethod.atGym,
                    icon: GymIcons.pin,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: BoxDecoration(
          color: t.background,
          border: Border(top: BorderSide(color: t.border)),
        ),
        child: SafeArea(
          top: false,
          child: AppButton(
            label: 'أكّد الاشتراك · ادفع في الجيم',
            busy: _busy,
            onPressed: _busy ? null : _confirm,
          ),
        ),
      ),
    );
  }

  Widget _methodCard(
    AppTokens t, {
    required PaymentMethod method,
    required GymIconData icon,
    Widget? child,
  }) {
    final bool selected = _method == method;
    return SurfaceCard(
      highlighted: selected,
      onTap: () => setState(() => _method = method),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              GymIcon(icon, size: 20, color: selected ? t.action : t.textMuted),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      method.label,
                      style: TextStyle(
                        color: t.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(method.note, style: AppText.meta(t, size: 13)),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              GymIcon(
                selected ? GymIcons.radioOn : GymIcons.radio,
                size: 18,
                color: selected ? t.action : t.textMuted,
              ),
            ],
          ),
          if (child != null) child,
        ],
      ),
    );
  }
}
