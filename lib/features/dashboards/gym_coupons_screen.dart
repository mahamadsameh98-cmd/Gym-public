import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/gym_coupon_store.dart';
import '../../models/gym_coupon.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

/// The codes a gym writes for its own gym.
///
/// Four fields: what it takes off, the most it may take off one subscription,
/// how many times it may be used, and the gym it belongs to. The gym is the
/// screen he is on, so he never picks it.
class GymCouponsScreen extends StatefulWidget {
  const GymCouponsScreen({
    super.key,
    required this.gymId,
    this.gymName = '',
    this.store,
  });

  final String gymId;
  final String gymName;
  final GymCouponStore? store;

  @override
  State<GymCouponsScreen> createState() => _GymCouponsScreenState();
}

class _GymCouponsScreenState extends State<GymCouponsScreen> {
  late final GymCouponStore _store = widget.store ?? GymCouponStore();

  final TextEditingController _code = TextEditingController();
  final TextEditingController _value = TextEditingController();
  final TextEditingController _cap = TextEditingController();
  final TextEditingController _limit = TextEditingController();

  CouponKind _kind = CouponKind.percent;
  List<GymCoupon>? _coupons;
  String? _problem;
  String? _note;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _code.text = _suggestCode();
    _load();
  }

  @override
  void dispose() {
    _code.dispose();
    _value.dispose();
    _cap.dispose();
    _limit.dispose();
    super.dispose();
  }

  /// A code he can keep as it is or change. Six letters and digits, no
  /// look-alikes: a member reads this off a poster or types it on a phone.
  String _suggestCode() {
    const String alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final Random rng = Random();
    final StringBuffer out = StringBuffer();
    for (int i = 0; i < 6; i++) {
      out.write(alphabet[rng.nextInt(alphabet.length)]);
    }
    return out.toString();
  }

  Future<void> _load() async {
    final List<GymCoupon> list = await _store.read(widget.gymId);
    if (mounted) {
      setState(() => _coupons = list);
    }
  }

  int? _number(TextEditingController c) => int.tryParse(c.text.trim());

  Future<void> _create() async {
    final String code = normalizeCouponCode(_code.text);
    final int? value = _number(_value);
    final int? cap = _number(_cap);
    final int? limit = _number(_limit);

    String? problem;
    if (code.isEmpty) {
      problem = 'اكتب كود للخصم.';
    } else if (value == null || value <= 0) {
      problem = _kind == CouponKind.percent
          ? 'اكتب نسبة الخصم من 1 لـ 100.'
          : 'اكتب مبلغ الخصم بالجنيه.';
    } else if (_kind == CouponKind.percent && value > 100) {
      problem = 'النسبة مش أكتر من 100%.';
    } else if (cap == null || cap <= 0) {
      problem = 'اكتب أقصى خصم بالجنيه، عشان الكود ما يخصمش أكتر من كده.';
    } else if (limit == null || limit <= 0) {
      problem = 'اكتب عدد مرات الاستخدام.';
    }
    if (problem != null) {
      setState(() {
        _problem = problem;
        _note = null;
      });
      return;
    }

    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await _store.create(GymCoupon(
        id: 'cp-${DateTime.now().microsecondsSinceEpoch}',
        gymId: widget.gymId,
        code: code,
        kind: _kind,
        value: value!,
        cap: cap!,
        usageLimit: limit!,
        createdAt: DateTime.now(),
      ));
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _note = 'الكود $code اتكتب. العضو بيكتبه وقت الاشتراك.';
        _value.clear();
        _cap.clear();
        _limit.clear();
        _code.text = _suggestCode();
      });
      await _load();
    } on StateError catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('كوبونات الخصم')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md, AppSpace.lg, 0),
            child: SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('كود جديد', style: AppText.h2(t, size: 16)),
                  const SizedBox(height: 6),
                  Text(
                    'الكود بيشتغل على اشتراك الجيم ده بس، وبيخصم من سعر الخطة '
                    'بحد أقصى بتحدده، ولمدة عدد استخدامات بتحدده.',
                    style: AppText.caption(t, size: 13),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      _kindChip(t, CouponKind.percent, 'نسبة %'),
                      _kindChip(t, CouponKind.fixed, 'مبلغ ثابت'),
                    ],
                  ),
                  const SizedBox(height: AppSpace.sm),
                  AppTextField(
                    key: const Key('coupon-code'),
                    controller: _code,
                    label: 'الكود',
                    textDirection: TextDirection.ltr,
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
                      LengthLimitingTextInputFormatter(12),
                    ],
                  ),
                  const SizedBox(height: AppSpace.sm),
                  AppTextField(
                    key: const Key('coupon-value'),
                    controller: _value,
                    label: _kind == CouponKind.percent
                        ? 'نسبة الخصم %'
                        : 'مبلغ الخصم بالجنيه',
                    keyboardType: TextInputType.number,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                  ),
                  const SizedBox(height: AppSpace.sm),
                  AppTextField(
                    key: const Key('coupon-cap'),
                    controller: _cap,
                    label: 'أقصى خصم بالجنيه',
                    keyboardType: TextInputType.number,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                  ),
                  const SizedBox(height: AppSpace.sm),
                  AppTextField(
                    key: const Key('coupon-limit'),
                    controller: _limit,
                    label: 'عدد مرات الاستخدام',
                    keyboardType: TextInputType.number,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                  ),
                  if (_problem != null) ...<Widget>[
                    const SizedBox(height: 6),
                    Text(_problem!,
                        key: const Key('coupon-problem'),
                        style: AppText.caption(t, size: 13)
                            .copyWith(color: t.danger)),
                  ],
                  if (_note != null) ...<Widget>[
                    const SizedBox(height: 6),
                    Text(_note!,
                        key: const Key('coupon-note'),
                        style: AppText.caption(t, size: 13)),
                  ],
                  const SizedBox(height: AppSpace.sm),
                  AppButton(
                    key: const Key('coupon-create'),
                    label: 'اعمل الكود',
                    busy: _busy,
                    onPressed: _busy ? null : _create,
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.lg, AppSpace.lg, 0),
            child: Text('الكودات', style: AppText.h2(t, size: 16)),
          ),
          if (_coupons != null && _coupons!.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.sm, AppSpace.lg, 0),
              child: Text('لسه مفيش كود. أول كود بتعمله هو اللي العضو هيشوفه شغال.',
                  key: const Key('coupon-empty'),
                  style: AppText.caption(t, size: 13)),
            ),
          for (final GymCoupon c in _coupons ?? const <GymCoupon>[])
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.sm, AppSpace.lg, 0),
              child: SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Text(c.code,
                            key: Key('coupon-row-${c.code}'),
                            style: AppText.h2(t, size: 16)
                                .copyWith(letterSpacing: 1.5)),
                        const SizedBox(width: 8),
                        Tag(
                          label: c.valueLabel,
                          tone: TagTone.action,
                        ),
                        const Spacer(),
                        Tag(
                          label: c.isSpent ? 'خلص' : 'شغال',
                          tone: c.isSpent ? TagTone.neutral : TagTone.action,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'أقصى خصم ${egp(c.cap)} · اتستخدم ${c.usedCount} من ${c.usageLimit}',
                      style: AppText.caption(t, size: 13),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _kindChip(AppTokens t, CouponKind kind, String label) {
    final bool on = _kind == kind;
    return AppButton(
      key: Key('coupon-kind-${kind.name}'),
      label: label,
      expand: false,
      tone: on ? AppButtonTone.primary : AppButtonTone.outline,
      onPressed: () => setState(() {
        _kind = kind;
        _problem = null;
      }),
    );
  }
}
