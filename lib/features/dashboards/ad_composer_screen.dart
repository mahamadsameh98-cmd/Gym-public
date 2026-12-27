// Writing an ad: the fields the platform sells on.
//
// Everything the member's card reads is written here, and nothing is invented
// on the card: a discount exists only when both prices are set, a countdown
// only when an end is set, and an audience only narrows a member out on a
// field the ad actually names.

import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/ads/ads_admin_store.dart';
import '../../data/geo/geo_catalog.dart';
import '../../models/ad.dart';
import '../../models/gym.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

class AdComposerScreen extends StatefulWidget {
  const AdComposerScreen({
    super.key,
    required this.store,
    required this.placement,
    this.api,
  });

  final AdsAdminStore store;
  final AdPlacement placement;
  final ApiClient? api;

  @override
  State<AdComposerScreen> createState() => _AdComposerScreenState();
}

class _AdComposerScreenState extends State<AdComposerScreen> {
  final TextEditingController _headline = TextEditingController();
  final TextEditingController _offer = TextEditingController();
  final TextEditingController _mediaUrl = TextEditingController();
  final TextEditingController _targetUrl = TextEditingController();
  final TextEditingController _priceNew = TextEditingController();
  final TextEditingController _priceOld = TextEditingController();
  final TextEditingController _countdown = TextEditingController();
  final TextEditingController _rotation = TextEditingController(text: '5');
  final TextEditingController _days = TextEditingController(text: '30');

  AdMedia _media = AdMedia.image;
  bool _countdownInHours = false;
  String? _sex;
  final TextEditingController _ageMin = TextEditingController();
  final TextEditingController _ageMax = TextEditingController();
  List<GeoRef> _areas = <GeoRef>[];
  String? _gymId;
  bool _busy = false;
  String _error = '';
  late Future<List<Gym>> _gyms =
      widget.api?.gyms() ?? Future<List<Gym>>.value(const <Gym>[]);

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      _headline,
      _offer,
      _mediaUrl,
      _targetUrl,
      _priceNew,
      _priceOld,
      _countdown,
      _rotation,
      _days,
      _ageMin,
      _ageMax,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  int? _int(TextEditingController c) {
    final String v = c.text.trim();
    if (v.isEmpty) {
      return null;
    }
    return int.tryParse(v);
  }

  Future<void> _pickArea() async {
    final GeoCatalog geo = await GeoCatalog.load();
    if (!mounted) {
      return;
    }
    final GeoRef? picked = await showModalBottomSheet<GeoRef>(
      context: context,
      isScrollControlled: true,
      backgroundColor: TokensScope.of(context).surface,
      builder: (BuildContext sheet) => _AreaPicker(catalog: geo),
    );
    if (picked != null && mounted) {
      setState(() => _areas = <GeoRef>[picked]);
    }
  }

  Future<void> _save() async {
    final String headline = _headline.text.trim();
    final String offer = _offer.text.trim();
    if (headline.isEmpty || offer.isEmpty) {
      setState(() => _error = 'اكتب سطر الإعلان وسطر العرض');
      return;
    }
    final int days = _int(_days) ?? 30;
    final int rotation = _int(_rotation) ?? 5;
    final int? countdown = _int(_countdown);
    final DateTime now = DateTime.now();
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final String id = await widget.store.create(SponsoredAd(
        id: '',
        gymId: _gymId ?? '',
        gymName: '',
        headline: headline,
        offer: offer,
        target: _gymId == null ? AdTarget.external : AdTarget.gym,
        targetRef: _gymId ?? _targetUrl.text.trim(),
        startsAt: now,
        endsAt: now.add(Duration(days: days)),
        active: true,
        media: _media,
        imageUrl: _media == AdMedia.image ? _mediaUrl.text.trim() : '',
        videoUrl: _media == AdMedia.video ? _mediaUrl.text.trim() : '',
        placement: widget.placement,
        audience: AdAudience(
          sex: _sex,
          ageMin: _int(_ageMin),
          ageMax: _int(_ageMax),
          areas: _areas,
        ),
        priceNew: _int(_priceNew),
        priceOld: _int(_priceOld),
        countdownEndsAt: countdown == null
            ? null
            : now.add(Duration(
                hours: _countdownInHours ? countdown : 0,
                days: _countdownInHours ? 0 : countdown,
              )),
        countdownInHours: _countdownInHours,
        rotationSeconds: rotation,
        links: _targetUrl.text.trim().isEmpty
            ? const <String>[]
            : <String>[_targetUrl.text.trim()],
      ));
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(id.isNotEmpty);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'مش قادرين نحفظ الإعلان دلوقتي');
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
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: AppSpace.xxl),
          children: <Widget>[
            ScreenHeader(
              title: 'إعلان جديد',
              subtitle: widget.placement.label,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  AppTextField(
                    key: const Key('ad-field-headline'),
                    controller: _headline,
                    label: 'سطر الإعلان',
                    hint: 'خصم 20% على أول شهر',
                  ),
                  const SizedBox(height: AppSpace.md),
                  AppTextField(
                    key: const Key('ad-field-offer'),
                    controller: _offer,
                    label: 'سطر العرض',
                    hint: 'العرض لآخر الشهر.',
                    maxLines: 2,
                  ),
                  const SizedBox(height: AppSpace.md),
                  _label(t, 'الصورة أو الفيديو'),
                  Row(
                    children: <Widget>[
                      _choice(t, 'صورة', _media == AdMedia.image,
                          () => setState(() => _media = AdMedia.image)),
                      const SizedBox(width: 8),
                      _choice(t, 'فيديو', _media == AdMedia.video,
                          () => setState(() => _media = AdMedia.video)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  AppTextField(
                    key: const Key('ad-field-media'),
                    controller: _mediaUrl,
                    label: _media == AdMedia.image ? 'لينك الصورة' : 'لينك الفيديو',
                    hint: 'https://',
                    textDirection: TextDirection.ltr,
                  ),
                  const SizedBox(height: AppSpace.md),
                  _label(t, 'الجيم صاحب الإعلان'),
                  FutureBuilder<List<Gym>>(
                    future: _gyms,
                    builder: (BuildContext context,
                        AsyncSnapshot<List<Gym>> snap) {
                      final List<Gym> gyms = snap.data ?? const <Gym>[];
                      if (gyms.isEmpty) {
                        return Text('من غير جيم: الإعلان هيفتح لينك.',
                            style: AppText.meta(t, size: 13));
                      }
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          for (final Gym g in gyms)
                            _choice(t, g.name, _gymId == g.id, () {
                              setState(() => _gymId =
                                  _gymId == g.id ? null : g.id);
                            }),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: AppSpace.md),
                  AppTextField(
                    key: const Key('ad-field-target'),
                    controller: _targetUrl,
                    label: 'لينك الإعلان (اختياري)',
                    hint: 'https://',
                    textDirection: TextDirection.ltr,
                  ),
                  const SizedBox(height: AppSpace.md),
                  _label(t, 'السعر (اختياري: السعر الجديد والقديم)'),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: AppTextField(
                          key: const Key('ad-field-price-new'),
                          controller: _priceNew,
                          label: 'الجديد',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AppTextField(
                          key: const Key('ad-field-price-old'),
                          controller: _priceOld,
                          label: 'القديم',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.md),
                  _label(t, 'العدّاد (اختياري)'),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: AppTextField(
                          key: const Key('ad-field-countdown'),
                          controller: _countdown,
                          label: 'المدة',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _choice(t, 'أيام', !_countdownInHours,
                          () => setState(() => _countdownInHours = false)),
                      const SizedBox(width: 8),
                      _choice(t, 'ساعات', _countdownInHours,
                          () => setState(() => _countdownInHours = true)),
                    ],
                  ),
                  const SizedBox(height: AppSpace.md),
                  _label(t, 'الجمهور'),
                  Wrap(
                    spacing: 8,
                    children: <Widget>[
                      _choice(t, 'الكل', _sex == null,
                          () => setState(() => _sex = null)),
                      _choice(t, 'رجال', _sex == 'male',
                          () => setState(() => _sex = 'male')),
                      _choice(t, 'نساء', _sex == 'female',
                          () => setState(() => _sex = 'female')),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: AppTextField(
                          key: const Key('ad-field-age-min'),
                          controller: _ageMin,
                          label: 'من سن',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AppTextField(
                          key: const Key('ad-field-age-max'),
                          controller: _ageMax,
                          label: 'لحد سن',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  AppButton(
                    key: const Key('ad-pick-area'),
                    label: _areas.isEmpty
                        ? 'حدد المنطقة (اختياري)'
                        : 'المنطقة: ${_areas.first.cityId ?? _areas.first.regionId ?? _areas.first.countryId}',
                    tone: AppButtonTone.outline,
                    height: 44,
                    onPressed: _pickArea,
                  ),
                  const SizedBox(height: AppSpace.md),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: AppTextField(
                          key: const Key('ad-field-rotation'),
                          controller: _rotation,
                          label: 'ثواني كل إعلان',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AppTextField(
                          key: const Key('ad-field-days'),
                          controller: _days,
                          label: 'شغال كام يوم',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  if (_error.isNotEmpty) ...<Widget>[
                    const SizedBox(height: AppSpace.md),
                    Text(_error,
                        style: AppText.caption(t, size: 13)
                            .copyWith(color: t.danger)),
                  ],
                  const SizedBox(height: AppSpace.lg),
                  AppButton(
                    key: const Key('ad-save'),
                    label: 'احفظ الإعلان',
                    busy: _busy,
                    onPressed: _busy ? null : _save,
                  ),
                  const SizedBox(height: AppSpace.md),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(AppTokens t, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text, style: AppText.caption(t, size: 13)),
      );

  Widget _choice(AppTokens t, String label, bool on, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: on ? t.tint : t.surfaceAlt,
          borderRadius: AppRadius.pillAll,
          border: Border.all(color: on ? t.action : t.border),
        ),
        child: Text(label,
            style: AppText.caption(t, size: 13).copyWith(
                color: on ? t.action : t.text,
                fontWeight: FontWeight.w600)),
      ),
    );
  }
}

/// The geo picker: the same generated lists the ad targeting stores ids from.
class _AreaPicker extends StatefulWidget {
  const _AreaPicker({required this.catalog});

  final GeoCatalog catalog;

  @override
  State<_AreaPicker> createState() => _AreaPickerState();
}

class _AreaPickerState extends State<_AreaPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final List<GeoMatch> hits = widget.catalog.search(_query);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AppTextField(
              key: const Key('area-search'),
              controller: TextEditingController(text: _query),
              label: 'دوّر على منطقة',
              onChanged: (String v) => setState(() => _query = v),
            ),
            const SizedBox(height: AppSpace.sm),
            SizedBox(
              height: 320,
              child: ListView(
                children: <Widget>[
                  for (final GeoMatch m in hits.take(20))
                    ListTile(
                      key: Key('area-${m.ref.cityId ?? m.ref.regionId ?? m.ref.countryId}'),
                      title: Text(m.label, style: AppText.body(t, size: 13)),
                      onTap: () => Navigator.of(context).pop(m.ref),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
