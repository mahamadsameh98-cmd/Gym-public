import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/plan.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

/// The plans a gym sells, written by the gym itself.
///
/// What the gym types here is what the member sees on its page: the same
/// documents (`gyms/{gymId}/plans`) the member's plans screen reads, so a price
/// the gym sets tonight is a price a member pays tomorrow. A gym with no plans
/// sells none — the seeded four are not put back in its place.
class GymPlanEditorScreen extends StatefulWidget {
  const GymPlanEditorScreen({
    super.key,
    required this.api,
    required this.gymId,
    required this.gymName,
  });

  final ApiClient api;
  final String gymId;
  final String gymName;

  @override
  State<GymPlanEditorScreen> createState() => _GymPlanEditorScreenState();
}

class _GymPlanEditorScreenState extends State<GymPlanEditorScreen> {
  List<PlanOffer>? _plans;
  String _error = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final List<PlanOffer> rows = await widget.api.gymPlanEditor(widget.gymId);
      if (!mounted) {
        return;
      }
      setState(() {
        _plans = rows;
        _error = '';
      });
    } on Object catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _plans = const <PlanOffer>[];
        _error = e is ProfileFailure ? e.message : 'الخطط ما وصلتش. جرّب تاني.';
      });
    }
  }

  Future<void> _add() async {
    final PlanOffer? offer = await _ask(null);
    if (offer == null) {
      return;
    }
    await _save(offer);
  }

  Future<void> _edit(PlanOffer offer) async {
    final PlanOffer? changed = await _ask(offer);
    if (changed == null) {
      return;
    }
    await _save(changed);
  }

  Future<void> _save(PlanOffer offer) async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      await widget.api.saveGymPlan(gymId: widget.gymId, offer: offer);
      await _load();
    } on Object catch (e) {
      if (mounted) {
        setState(() => _error =
            e is ProfileFailure ? e.message : 'الخطة ما اتحفظتش. جرّب تاني.');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _delete(PlanOffer offer) async {
    final bool? sure = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('تحذف الخطة دي؟'),
        content: Text(
            'خطة «${offer.plan.name}» هتتشال من صفحة الجيم، ومش هيعرف يشتريها حد. '
            'الاشتراكات اللي اتجابت بيها مش بتتغير.'),
        actions: <Widget>[
          TextButton(
            key: const Key('plan-delete-cancel'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('رجوع'),
          ),
          TextButton(
            key: const Key('plan-delete-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('احذف'),
          ),
        ],
      ),
    );
    if (sure != true || _busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.api
          .deleteGymPlan(gymId: widget.gymId, planId: offer.plan.id);
      await _load();
    } on Object catch (e) {
      if (mounted) {
        setState(() => _error =
            e is ProfileFailure ? e.message : 'الخطة ما اتحذفتش. جرّب تاني.');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  /// The form. Null is a cancel, and a cancel writes nothing.
  Future<PlanOffer?> _ask(PlanOffer? existing) async {
    return Navigator.of(context).push<PlanOffer>(
      MaterialPageRoute<PlanOffer>(
        builder: (BuildContext _) => _PlanForm(
          gymId: widget.gymId,
          existing: existing,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final List<PlanOffer> plans = _plans ?? const <PlanOffer>[];
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: AppSpace.xl),
          children: <Widget>[
            ScreenHeader(
              title: 'خطط الجيم',
              subtitle: widget.gymName,
            ),
            Padding(
              padding:
                  const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, 0),
              child: Text(
                'الخطط اللي بتكتبها هنا هي اللي العضو بيشوفها على صفحة جيمك. '
                'جيم من غير خطط مش بيعرض حاجة للبيع.',
                key: const Key('plan-editor-note'),
                style: AppText.meta(t, size: 13),
              ),
            ),
            const SizedBox(height: AppSpace.md),
            if (_error.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
                child: SurfaceCard(
                  child: Text(_error,
                      key: const Key('plan-editor-error'),
                      style: AppText.body(t).copyWith(color: t.danger)),
                ),
              ),
            if (_plans == null)
              Center(child: CircularProgressIndicator(color: t.action))
            else if (plans.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                child: SurfaceCard(
                  child: Text(
                    'مفيش خطط لسه. أضف أول خطة، وهي اللي هتظهر للعضو.',
                    key: const Key('plan-editor-empty'),
                    style: AppText.body(t),
                  ),
                ),
              )
            else
              for (final PlanOffer offer in plans)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
                  child: _row(t, offer),
                ),
            const SizedBox(height: AppSpace.sm),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: AppButton(
                key: const Key('plan-add'),
                label: 'أضف خطة',
                arrow: false,
                onPressed: _busy ? null : _add,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(AppTokens t, PlanOffer offer) {
    return SurfaceCard(
      key: Key('plan-row-${offer.plan.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(offer.plan.name,
                    style: AppText.label(t, size: 14)),
              ),
              Text('${arabicDigits(offer.price)} ج.م',
                  style: AppText.label(t, size: 14)),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              Tag(label: offer.plan.durationLabel, tone: TagTone.neutral),
              const SizedBox(width: 6),
              if (offer.plan.includesTrainer)
                const Tag(label: 'مع مدرب', tone: TagTone.neutral),
              if (offer.discounted) ...<Widget>[
                const SizedBox(width: 6),
                Tag(
                  label: 'قبل الخصم ${arabicDigits(offer.listPrice!)}',
                  tone: TagTone.neutral,
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              TextButton(
                key: Key('plan-edit-${offer.plan.id}'),
                onPressed: _busy ? null : () => _edit(offer),
                child: const Text('تعديل'),
              ),
              TextButton(
                key: Key('plan-delete-${offer.plan.id}'),
                onPressed: _busy ? null : () => _delete(offer),
                child: const Text('حذف'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The form that writes one plan. Everything on it lands in the document the
/// member's screen reads, so a field here that the reader ignores would be a
/// question the gym answers for nothing — the two lists are kept the same.
class _PlanForm extends StatefulWidget {
  const _PlanForm({required this.gymId, this.existing});

  final String gymId;
  final PlanOffer? existing;

  @override
  State<_PlanForm> createState() => _PlanFormState();
}

class _PlanFormState extends State<_PlanForm> {
  late final TextEditingController _name =
      TextEditingController(text: widget.existing?.plan.name ?? '');
  late final TextEditingController _price = TextEditingController(
      text: widget.existing == null ? '' : '${widget.existing!.price}');
  late final TextEditingController _listPrice = TextEditingController(
      text: widget.existing?.listPrice == null
          ? ''
          : '${widget.existing!.listPrice}');
  late final TextEditingController _note =
      TextEditingController(text: widget.existing?.note ?? '');
  late PlanPeriod _period =
      widget.existing?.plan.period ?? PlanPeriod.monthly;
  late bool _trainer = widget.existing?.plan.includesTrainer ?? false;
  String _error = '';

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _listPrice.dispose();
    _note.dispose();
    super.dispose();
  }

  /// Latin digits, whatever the keyboard sent: the app writes every number in
  /// Latin digits, and a price typed on an Arabic keyboard is still a price.
  /// The digits are recognised by code point, not by a literal: a screen that
  /// carries Arabic-Indic digits in its source is a screen the digit guard
  /// fails, and it would be right to fail it.
  static String _digits(String raw) {
    final StringBuffer out = StringBuffer();
    for (final int code in raw.trim().runes) {
      if (code >= 0x0660 && code <= 0x0669) {
        out.writeCharCode(0x30 + (code - 0x0660));
      } else if (code >= 0x06F0 && code <= 0x06F9) {
        out.writeCharCode(0x30 + (code - 0x06F0));
      } else {
        out.writeCharCode(code);
      }
    }
    return out.toString();
  }

  void _submit() {
    final String name = _name.text.trim();
    final int? price = int.tryParse(_digits(_price.text));
    final String listRaw = _digits(_listPrice.text);
    final int? listPrice = listRaw.isEmpty ? null : int.tryParse(listRaw);
    if (name.isEmpty) {
      setState(() => _error = 'اكتب اسم الخطة.');
      return;
    }
    if (price == null || price <= 0) {
      setState(() => _error = 'اكتب سعر أكبر من صفر.');
      return;
    }
    if (listRaw.isNotEmpty && (listPrice == null || listPrice <= price)) {
      setState(() => _error = 'السعر قبل الخصم لازم يبقى أكبر من السعر.');
      return;
    }
    final PlanOffer offer = PlanOffer(
      plan: Plan(
        id: widget.existing?.plan.id ??
            'plan-${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        durationLabel: widget.existing?.plan.durationLabel ?? _labelOf(_period),
        period: _period,
        includesTrainer: _trainer,
        includes: widget.existing?.plan.includes ?? const <String>[],
      ),
      price: price,
      listPrice: listPrice,
      badge: widget.existing?.badge ?? '',
      note: _note.text.trim(),
    );
    Navigator.of(context).pop(offer);
  }

  static String _labelOf(PlanPeriod period) {
    switch (period) {
      case PlanPeriod.daily:
        return 'يوم';
      case PlanPeriod.halfMonth:
        return 'أسبوعين';
      case PlanPeriod.monthly:
        return 'شهر';
      case PlanPeriod.yearly:
        return 'سنة';
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: AppSpace.xl),
          children: <Widget>[
            ScreenHeader(
              title: widget.existing == null ? 'خطة جديدة' : 'تعديل الخطة',
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: AppTextField(
                key: const Key('plan-name'),
                controller: _name,
                label: 'اسم الخطة',
              ),
            ),
            const SizedBox(height: AppSpace.md),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final PlanPeriod period in PlanPeriod.values)
                    ChoiceChip(
                      key: Key('plan-period-${period.name}'),
                      label: Text(period.label),
                      selected: _period == period,
                      onSelected: (bool _) => setState(() => _period = period),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.md),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: AppTextField(
                      key: const Key('plan-price'),
                      controller: _price,
                      label: 'السعر (ج.م)',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: AppTextField(
                      key: const Key('plan-list-price'),
                      controller: _listPrice,
                      label: 'قبل الخصم (اختياري)',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.md),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: SwitchListTile(
                key: const Key('plan-trainer'),
                value: _trainer,
                onChanged: (bool v) => setState(() => _trainer = v),
                title: const Text('الخطة مع مدرب'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: AppTextField(
                key: const Key('plan-note'),
                controller: _note,
                label: 'ملاحظة تظهر للعضو (اختياري)',
              ),
            ),
            if (_error.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg, AppSpace.sm, AppSpace.lg, 0),
                child: Text(_error,
                    key: const Key('plan-form-error'),
                    style: AppText.body(t).copyWith(color: t.danger)),
              ),
            const SizedBox(height: AppSpace.lg),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: AppButton(
                key: const Key('plan-save'),
                label: 'احفظ الخطة',
                arrow: false,
                onPressed: _submit,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
