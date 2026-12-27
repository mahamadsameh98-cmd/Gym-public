import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/ad_reveal_store.dart';
import '../../data/api_client.dart';
import '../../models/money.dart';
import '../../models/platform_settings.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import 'platform_plans_screen.dart';

/// The platform owner sets his own commission here.
///
/// Two numbers, and the arithmetic takes the three states it needs: a flat
/// amount only, a percentage only, both added together, or nothing at all. The
/// preview is the same [PlatformFees.commissionOn] every charge uses, so what
/// he sees is what a member's checkout will divide by.
class PlatformFeeSettingsScreen extends StatefulWidget {
  const PlatformFeeSettingsScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<PlatformFeeSettingsScreen> createState() =>
      _PlatformFeeSettingsScreenState();
}

class _PlatformFeeSettingsScreenState extends State<PlatformFeeSettingsScreen> {
  final TextEditingController _fixed = TextEditingController();
  final TextEditingController _percent = TextEditingController();
  final TextEditingController _subscription = TextEditingController();
  final TextEditingController _freeDays = TextEditingController();
  int _savedSubscription = 0;

  /// The full-screen ad's interval: one setting, read and written here.
  final AdRevealStore _adReveal = AdRevealStore();
  final TextEditingController _adEvery = TextEditingController();
  String _adSaved = '';
  bool _freeOpenEnded = false;
  String _freeError = '';
  String _freeSaved = '';
  bool _loaded = false;
  bool _busy = false;
  bool _illustrative = true;
  String _error = '';
  String _saved = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final PlatformSettings settings = await widget.api.platformSettings();
    final PlatformFees fees = settings.fees;
    if (!mounted) {
      return;
    }
    setState(() {
      _savedSubscription = settings.gymSubscriptionPrice;
      _subscription.text = settings.gymSubscriptionPrice == 0
          ? ''
          : '${settings.gymSubscriptionPrice}';
      _fixed.text = fees.commissionFixed == 0 ? '' : '${fees.commissionFixed}';
      _percent.text = fees.commissionPercent == 0
          ? ''
          : _trimPercent(fees.commissionPercent);
      _illustrative = fees.illustrative && !fees.isConfigured;
      _freeOpenEnded = settings.freeOpenEnded;
      _freeDays.text = settings.freeDays == 0 ? '' : '${settings.freeDays}';
      _loaded = true;
    });
    final int every = await _adReveal.interval();
    if (!mounted) {
      return;
    }
    setState(() {
      _adEvery.text = '$every';
    });
  }

  Future<void> _saveAdInterval() async {
    final int? every = int.tryParse(_adEvery.text.trim());
    if (every == null || every < 1) {
      setState(() => _adSaved = 'الفتحة رقم واحد مش فتحة: اكتب رقم من 1 وطالع.');
      return;
    }
    await _adReveal.setInterval(every);
    if (!mounted) {
      return;
    }
    setState(() => _adSaved = 'محفوظ: الإعلان بيفتح كل $every فتحة للتطبيق.');
  }

  static String _trimPercent(double value) {
    final String text = value.toStringAsFixed(2);
    return text
        .replaceAll(RegExp(r'0+$'), '')
        .replaceAll(RegExp(r'\.$'), '');
  }

  @override
  void dispose() {
    _fixed.dispose();
    _percent.dispose();
    _subscription.dispose();
    _freeDays.dispose();
    super.dispose();
  }

  int get _fixedValue => int.tryParse(_fixed.text.trim()) ?? 0;
  double get _percentValue => double.tryParse(_percent.text.trim()) ?? 0;

  PlatformFees get _preview => PlatformFees(
        commissionFixed: _fixedValue,
        commissionPercent: _percentValue,
        isConfigured: true,
      );

  String get _stateLabel {
    final bool fixed = _fixedValue > 0;
    final bool percent = _percentValue > 0;
    if (fixed && percent) {
      return 'مبلغ ثابت + نسبة';
    }
    if (fixed) {
      return 'مبلغ ثابت';
    }
    if (percent) {
      return 'نسبة';
    }
    return 'مفيش عمولة';
  }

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
      await widget.api.setPlatformFees(
        fixed: _fixedValue,
        percent: _percentValue,
      );
      // The gym's subscription price is its own number: saving the commission
      // must not touch it, and the two are never added together.
      await widget.api.setGymSubscriptionPrice(
          int.tryParse(_subscription.text.trim()) ?? 0);
      if (!mounted) {
        return;
      }
      setState(() {
        _illustrative = false;
        _saved = 'العمولة اتحفظت.';
      });
    } on StateError catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _error = e.message);
    } on ArgumentError {
      if (!mounted) {
        return;
      }
      setState(() => _error = 'العمولة مش بالسالب.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  int get _freeDaysValue => int.tryParse(_freeDays.text.trim()) ?? 0;

  String get _freePeriodLabel {
    if (_freeOpenEnded) {
      return 'مفتوحة من غير نهاية';
    }
    return _freeDaysValue > 0 ? '$_freeDaysValue يوم' : 'مش متحددة';
  }

  /// The free period is its own setting, saved on its own: it is not a price
  /// and it is never mixed into the commission.
  Future<void> _saveFreePeriod() async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _freeError = '';
      _freeSaved = '';
    });
    try {
      await widget.api.setFreePeriod(
        days: _freeDaysValue,
        openEnded: _freeOpenEnded,
      );
      if (!mounted) {
        return;
      }
      setState(() => _freeSaved = 'الفترة المجانية اتحفظت.');
    } on StateError catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _freeError = e.message);
    } on ArgumentError {
      if (!mounted) {
        return;
      }
      setState(() => _freeError = 'المدة مش بالسالب.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final PlatformFees fees = _preview;
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            const ScreenHeader(
              title: 'عمولة المنصة',
              subtitle: 'صاحب المنصة هو اللي بيحددها',
            ),
            if (_illustrative)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: t.tintAlt,
                    borderRadius: AppRadius.cardAll,
                    border: Border.all(color: t.bannerBorder),
                  ),
                  child: Text(
                    'اللي تحت ده مثال توضيحي عشان تشوف الحساب شغال، مش رقم نهائي. '
                    'اكتب أرقامك واحفظ، وهي اللي هتتحسب على كل دفعة.',
                    key: const Key('fee-illustrative-banner'),
                    style: AppText.meta(t, size: 13),
                  ),
                ),
              ),
            const SectionHeader(title: 'المبلغ الثابت'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SurfaceCard(
                child: TextField(
                  key: const Key('fee-fixed-field'),
                  controller: _fixed,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  textAlign: TextAlign.start,
                  style: AppText.body(t, size: 14),
                  decoration: InputDecoration(
                    hintText: 'بالجنيه، وفاضية لو مش عايزها',
                    hintStyle: AppText.meta(t, size: 13),
                    border: InputBorder.none,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ),
            const SectionHeader(title: 'النسبة'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SurfaceCard(
                child: TextField(
                  key: const Key('fee-percent-field'),
                  controller: _percent,
                  keyboardType: const TextInputType.numberWithOptions(
                      decimal: true),
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  textAlign: TextAlign.start,
                  style: AppText.body(t, size: 14),
                  decoration: InputDecoration(
                    hintText: '٪ من كل دفعة، وفاضية لو مش عايزها',
                    hintStyle: AppText.meta(t, size: 13),
                    border: InputBorder.none,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ),
            const SectionHeader(title: 'سعر اشتراك الجيم'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'ده اللي الجيم بيدفعه للمنصة عشان يبقى موجود عليها. '
                      'سعر واحد لكل الجيمات، ومش بيتجمع مع العمولة.',
                      style: AppText.meta(t, size: 13),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('gym-subscription-field'),
                      controller: _subscription,
                      keyboardType: TextInputType.number,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      textAlign: TextAlign.start,
                      style: AppText.body(t, size: 14),
                      decoration: InputDecoration(
                        hintText: 'بالجنيه',
                        hintStyle: AppText.meta(t, size: 13),
                        border: InputBorder.none,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    Text(
                      PlatformSettings.gymSubscriptionPeriodLabel,
                      key: const Key('gym-subscription-period'),
                      style: AppText.meta(t, size: 13),
                    ),
                  ],
                ),
              ),
            ),
            const SectionHeader(title: 'خطط الاشتراك'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SurfaceCard(
                key: const Key('open-plans-editor'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (BuildContext _) =>
                        PlatformPlansScreen(api: widget.api),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text('المدد والأسعار',
                          style: AppText.label(t, size: 13.5)),
                    ),
                    Text('مدة جديدة مش محتاجة كود',
                        style: AppText.meta(t, size: 13)),
                    const SizedBox(width: 6),
                    GymIcon(GymIcons.chevron, size: 14, color: t.textFaint),
                  ],
                ),
              ),
            ),
            const SectionHeader(title: 'الفترة المجانية للحسابات الجديدة'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'كل حساب جديد، جيم أو مدرب أو عضو، بيفتح كامل من غير دفع. '
                      'اكتب عدد الأيام، أو خليها مفتوحة من غير نهاية.',
                      style: AppText.meta(t, size: 13),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('free-period-days'),
                      controller: _freeDays,
                      enabled: !_freeOpenEnded,
                      keyboardType: TextInputType.number,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      textAlign: TextAlign.start,
                      style: AppText.body(t, size: 14),
                      decoration: InputDecoration(
                        hintText: 'عدد الأيام',
                        hintStyle: AppText.meta(t, size: 13),
                        border: InputBorder.none,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'مفتوحة من غير نهاية',
                            style: AppText.label(t, size: 13),
                          ),
                        ),
                        Switch(
                          key: const Key('free-period-open-ended'),
                          value: _freeOpenEnded,
                          onChanged: (bool on) => setState(() {
                            _freeOpenEnded = on;
                          }),
                        ),
                      ],
                    ),
                    Text(
                      _freePeriodLabel,
                      key: const Key('free-period-state'),
                      style: AppText.meta(t, size: 13),
                    ),
                    const SizedBox(height: 8),
                    AppButton(
                      key: const Key('free-period-save'),
                      label: 'احفظ الفترة',
                      arrow: false,
                      expand: false,
                      onPressed: _loaded && !_busy ? _saveFreePeriod : null,
                    ),
                    if (_freeError.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          _freeError,
                          key: const Key('free-period-error'),
                          style: AppText.meta(t, size: 13)
                              .copyWith(color: t.danger),
                        ),
                      ),
                    if (_freeSaved.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          _freeSaved,
                          key: const Key('free-period-saved'),
                          style: AppText.meta(t, size: 13)
                              .copyWith(color: t.action),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SectionHeader(title: 'الإعلان اللي بيفتح لوحده'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'الإعلان المدفوع بيفتح على الشاشة كل عدد معين من فتحات '
                      'التطبيق، لكل حساب على جهازه. مش بيظهر لحساب مشترك في '
                      'البريميوم، اللي بيشوفه هو البانر والإعلانات جوه الصفحات.',
                      style: AppText.meta(t, size: 13),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('ad-interval'),
                      controller: _adEvery,
                      keyboardType: TextInputType.number,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      textAlign: TextAlign.start,
                      style: AppText.body(t, size: 14),
                      decoration: InputDecoration(
                        hintText: 'كل كام فتحة',
                        hintStyle: AppText.meta(t, size: 13),
                        border: InputBorder.none,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    Text(
                      _adEvery.text.trim().isEmpty
                          ? 'اكتب رقم الفتحات.'
                          : 'بيفتح مرة كل ${_adEvery.text.trim()} فتحة للتطبيق.',
                      key: const Key('ad-interval-state'),
                      style: AppText.meta(t, size: 13),
                    ),
                    const SizedBox(height: 8),
                    AppButton(
                      key: const Key('ad-interval-save'),
                      label: 'احفظ عدد الفتحات',
                      arrow: false,
                      expand: false,
                      onPressed: _loaded ? _saveAdInterval : null,
                    ),
                    if (_adSaved.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          _adSaved,
                          key: const Key('ad-interval-saved'),
                          style: AppText.meta(t, size: 13)
                              .copyWith(color: t.action),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SectionHeader(title: 'الحساب على دفعة 1,000 ج.م'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SurfaceCard(
                child: Column(
                  children: <Widget>[
                    KeyValueRow(label: 'الحالة', value: _stateLabel),
                    KeyValueRow(
                      label: 'عمولة المنصة',
                      value: egp(fees.commissionOn(1000)),
                      emphasise: true,
                    ),
                    KeyValueRow(
                      label: 'اللي بيوصل للمقدم',
                      value: egp(MoneySplit.of(1000, fees: fees).providerShare),
                    ),
                    KeyValueRow(
                      label: 'مصاريف الدفع',
                      value: egp(MoneySplit.of(1000, fees: fees).gatewayFee),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'بتتحسب على أي دفعة بتعدي على المنصة: جيم، مدرب، أو أخصائي تغذية. '
                'ولو سيبت الاتنين فاضيين، المنصة مش بتاخد حاجة.',
                style: AppText.meta(t, size: 13),
              ),
            ),
            if (_error.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Text(
                  _error,
                  key: const Key('fee-error'),
                  style: AppText.meta(t, size: 13).copyWith(color: t.danger),
                ),
              ),
            if (_saved.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Text(
                  _saved,
                  key: const Key('fee-saved'),
                  style: AppText.meta(t, size: 13)
                      .copyWith(color: t.action),
                ),
              ),
            const SizedBox(height: 24),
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
            label: _busy ? 'بيتحفظ...' : 'احفظ العمولة',
            arrow: false,
            busy: _busy,
            onPressed: _loaded ? _save : null,
          ),
        ),
      ),
    );
  }
}
