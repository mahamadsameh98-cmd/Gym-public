import 'package:flutter/material.dart';

import '../../data/provider_price_store.dart';
import '../../models/priced_item.dart';
import '../../models/provider_price.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/price_pair_line.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

/// The provider's own price: what he charges now, what it was before when he
/// is running an offer, and the unit he charges in.
///
/// He types two numbers and picks a unit; the percentage on his card is worked
/// out from the pair, so nobody types a discount that the numbers do not
/// support.
class ProviderPricesScreen extends StatefulWidget {
  const ProviderPricesScreen({
    super.key,
    required this.providerId,
    this.defaultUnit = PriceUnit.session,
  });

  final String providerId;

  /// The unit the provider's kind usually sells in, used until he picks one.
  final PriceUnit defaultUnit;

  @override
  State<ProviderPricesScreen> createState() => _ProviderPricesScreenState();
}

class _ProviderPricesScreenState extends State<ProviderPricesScreen> {
  final TextEditingController _now = TextEditingController();
  final TextEditingController _was = TextEditingController();
  final ProviderPriceStore _store = ProviderPriceStore();
  PriceUnit _unit = PriceUnit.session;
  bool _busy = false;
  bool _ready = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _unit = widget.defaultUnit;
    _load();
  }

  Future<void> _load() async {
    final ProviderPrice? saved = await _store.read(widget.providerId);
    if (!mounted) {
      return;
    }
    setState(() {
      if (saved != null) {
        _now.text = '${saved.priced.price}';
        _was.text = saved.priced.priceBefore == null
            ? ''
            : '${saved.priced.priceBefore}';
        _unit = saved.unit;
      }
      _ready = true;
    });
  }

  @override
  void dispose() {
    _now.dispose();
    _was.dispose();
    super.dispose();
  }

  /// The pair as the member's card would read it, or null while the fields do
  /// not make a price.
  ProviderPrice? get _preview {
    final int? price = int.tryParse(_now.text.trim());
    if (price == null || price <= 0) {
      return null;
    }
    final int? before = int.tryParse(_was.text.trim());
    return ProviderPrice(
      priced: PricedItem(
        price: price,
        priceBefore: before != null && before > price ? before : null,
      ),
      unit: _unit,
    );
  }

  Future<void> _save() async {
    if (_busy) {
      return;
    }
    final int? price = int.tryParse(_now.text.trim());
    if (price == null || price <= 0) {
      setState(() => _message = 'اكتب سعرك الحالي، رقم صحيح أكبر من صفر.');
      return;
    }
    final int? before = int.tryParse(_was.text.trim());
    if (_was.text.trim().isNotEmpty && (before == null || before <= price)) {
      setState(() =>
          _message = 'السعر قبل الخصم لازم يكون أعلى من سعرك الحالي.');
      return;
    }
    setState(() => _busy = true);
    try {
      final ProviderPrice value = ProviderPrice(
        priced: PricedItem(price: price, priceBefore: before),
        unit: _unit,
      );
      await _store.write(widget.providerId, value);
      if (mounted) {
        final int? off = value.savingsPercent;
        setState(() {
          _message = off == null
              ? 'سعرك اتحفظ: ${ltr(value.label)}.'
              : 'سعرك اتحفظ، والخصم اللي هيظهر على الكارت ${ltr('$off%')}.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'مقدرناش نحفظ السعر.');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    const EdgeInsets pad = EdgeInsets.fromLTRB(16, 0, 16, 8);
    final ProviderPrice? preview = _preview;
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: ListView(
          children: <Widget>[
            const ScreenHeader(
              title: 'أسعاري',
              subtitle: 'السعر اللي بيظهر على كارتك للناس',
            ),
            if (!_ready)
              const Padding(
                padding: pad,
                child: SizedBox(
                    height: 40,
                    child: Center(child: CircularProgressIndicator())),
              )
            else ...<Widget>[
              Padding(
                padding: pad,
                child: SurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('سعرك الحالي', style: AppText.title(t, size: 15)),
                      const SizedBox(height: 8),
                      AppTextField(
                        key: const Key('price-now-field'),
                        controller: _now,
                        label: 'السعر الحالي (ج.م)',
                        hint: 'مثال: 1450',
                        keyboardType: TextInputType.number,
                        textDirection: TextDirection.ltr,
                        onChanged: (_) => setState(() => _message = null),
                      ),
                      const SizedBox(height: 12),
                      AppTextField(
                        key: const Key('price-was-field'),
                        controller: _was,
                        label: 'السعر قبل الخصم (اختياري)',
                        hint: 'سيبه فاضي لو مفيش خصم',
                        keyboardType: TextInputType.number,
                        textDirection: TextDirection.ltr,
                        onChanged: (_) => setState(() => _message = null),
                      ),
                      const SizedBox(height: 12),
                      Text('السعر ده عن إيه؟', style: AppText.meta(t, size: 13)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          for (final PriceUnit u in PriceUnit.values)
                            ChoiceChip(
                              key: Key('price-unit-${u.name}'),
                              label: Text(u.pickerLabel),
                              selected: _unit == u,
                              onSelected: (_) => setState(() => _unit = u),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (preview != null)
                Padding(
                  padding: pad,
                  child: SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('كده هيظهر على كارتك',
                            style: AppText.meta(t, size: 13)),
                        const SizedBox(height: 8),
                        PricePairLine(
                            price: preview, keyPrefix: 'price-preview'),
                        if (preview.savingsPercent == null) ...<Widget>[
                          const SizedBox(height: 6),
                          Text(
                            'مفيش خصم: الكارت هيعرض السعر الحالي بس.',
                            style: AppText.meta(t, size: 13),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              Padding(
                padding: pad,
                child: AppButton(
                  key: const Key('price-save'),
                  label: 'احفظ سعري',
                  onPressed: _busy ? null : _save,
                ),
              ),
              if (_message != null)
                Padding(
                  padding: pad,
                  child: Text(_message!, style: AppText.meta(t, size: 13)),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
