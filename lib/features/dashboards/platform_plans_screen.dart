import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/api_client.dart';
import '../../models/platform_settings.dart';
import '../../models/subscription_plan.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

/// The platform's plans, edited by the owner.
///
/// He sets a duration and a price. He never types an old price and never types
/// a percentage: both are computed from the monthly rate and the duration, so a
/// plan he adds tonight reads correctly the moment it is saved.
class PlatformPlansScreen extends StatefulWidget {
  const PlatformPlansScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<PlatformPlansScreen> createState() => _PlatformPlansScreenState();
}

class _Row {
  _Row({required int months, required int price})
      : months = TextEditingController(text: '$months'),
        price = TextEditingController(text: '$price');

  final TextEditingController months;
  final TextEditingController price;

  int get monthsValue => int.tryParse(months.text.trim()) ?? 0;
  int get priceValue => int.tryParse(price.text.trim()) ?? 0;

  void dispose() {
    months.dispose();
    price.dispose();
  }
}

class _PlatformPlansScreenState extends State<PlatformPlansScreen> {
  final List<_Row> _rows = <_Row>[];
  bool _loaded = false;
  bool _busy = false;
  String _error = '';
  String _saved = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final PlatformSettings settings = await widget.api.platformSettings();
    if (!mounted) {
      return;
    }
    setState(() {
      _rows
        ..clear()
        ..addAll(settings.plans.map((SubscriptionPlan p) =>
            _Row(months: p.months, price: p.price)));
      _loaded = true;
    });
  }

  @override
  void dispose() {
    for (final _Row r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  int get _monthlyRate {
    for (final _Row r in _rows) {
      if (r.monthsValue == 1) {
        return r.priceValue;
      }
    }
    return 0;
  }

  List<SubscriptionPlan> get _plans => <SubscriptionPlan>[
        for (final _Row r in _rows)
          if (r.monthsValue > 0) SubscriptionPlan(months: r.monthsValue, price: r.priceValue),
      ];

  Future<void> _save() async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
      _saved = '';
    });
    try {
      await widget.api.setPlans(_plans);
      if (!mounted) {
        return;
      }
      setState(() => _saved = 'الخطط اتحفظت.');
    } on StateError catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _error = e.message);
    } on ArgumentError {
      if (!mounted) {
        return;
      }
      setState(() => _error = 'المدة والسعر لازم يكونوا موجبين.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _addRow() {
    setState(() {
      // A duration the owner types; nothing in the app needs a new build for it.
      _rows.add(_Row(months: 0, price: 0));
    });
  }

  void _removeRow(_Row row) {
    setState(() {
      _rows.remove(row);
      row.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final int monthly = _monthlyRate;
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            const ScreenHeader(
              title: 'خطط الاشتراك',
              subtitle: 'المدد والأسعار اللي الجيم بيختار منها',
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg, AppSpace.sm, AppSpace.lg, 0),
              child: Text(
                'السعر القديم هو سعر الشهر في عدد الشهور، والتوفير محسوب من الاتنين. '
                'مش بتكتب سعر قديم ولا نسبة، ومدة جديدة مش محتاجة كود.',
                key: const Key('plans-editor-note'),
                style: AppText.meta(t, size: 13),
              ),
            ),
            const SizedBox(height: AppSpace.md),
            if (!_loaded)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator(color: t.action)),
              )
            else ...<Widget>[
              for (int i = 0; i < _rows.length; i++)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
                  child: _planRow(t, _rows[i], i, monthly),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                child: AppButton(
                  key: const Key('plans-add-duration'),
                  label: 'أضف مدة',
                  tone: AppButtonTone.outline,
                  arrow: false,
                  expand: false,
                  onPressed: _addRow,
                ),
              ),
              if (_error.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Text(_error,
                      key: const Key('plans-error'),
                      style: AppText.meta(t, size: 13)
                          .copyWith(color: t.danger)),
                ),
              if (_saved.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Text(_saved,
                      key: const Key('plans-saved'),
                      style: AppText.meta(t, size: 13)
                          .copyWith(color: t.action)),
                ),
            ],
            const SizedBox(height: AppSpace.xl),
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
            key: const Key('plans-save'),
            label: _busy ? 'بيتحفظ...' : 'احفظ الخطط',
            arrow: false,
            busy: _busy,
            onPressed: _loaded && !_busy ? _save : null,
          ),
        ),
      ),
    );
  }

  Widget _planRow(AppTokens t, _Row row, int index, int monthly) {
    final SubscriptionPlan? plan = row.monthsValue > 0
        ? SubscriptionPlan(months: row.monthsValue, price: row.priceValue)
        : null;
    final int? old = plan != null && plan.hasDiscountFrom(monthly)
        ? plan.oldPriceFrom(monthly)
        : null;
    final int? percent = plan?.savingsPercentFrom(monthly);
    return SurfaceCard(
      key: Key('plan-row-$index'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: Key('plan-months-$index'),
                  controller: row.months,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  style: AppText.body(t, size: 14),
                  decoration: InputDecoration(
                    labelText: 'المدة بالشهور',
                    labelStyle: AppText.meta(t, size: 13),
                    border: InputBorder.none,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: TextField(
                  key: Key('plan-price-$index'),
                  controller: row.price,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  style: AppText.body(t, size: 14),
                  decoration: InputDecoration(
                    labelText: 'السعر بالجنيه',
                    labelStyle: AppText.meta(t, size: 13),
                    border: InputBorder.none,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  plan == null
                      ? 'اكتب المدة'
                      : (old == null
                          ? 'من غير خصم'
                          : 'قبل الخصم ${egp(old)} · وفّر \u2066$percent%\u2069'),
                  key: Key('plan-derived-$index'),
                  style: AppText.meta(t, size: 13)
                      .copyWith(color: old == null ? t.textMuted : t.action),
                ),
              ),
              InkWell(
                key: Key('plan-remove-$index'),
                onTap: () => _removeRow(row),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  // A word, not a padlock: this deletes a duration, it does not
                  // lock anything.
                  child: Text('امسح',
                      style: AppText.meta(t, size: 13)
                          .copyWith(color: t.danger)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
