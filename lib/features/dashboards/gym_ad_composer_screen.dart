import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/ad.dart';
import '../../models/gym.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

/// The platform owner writes a sponsored ad.
///
/// The ad is the owner's, not the gym's: the gym does not write one, which is
/// why this screen is reached from the admin panel and not from a gym's
/// dashboard. Writing it publishes it for thirty days, and the owner can close
/// it early from the same panel.
class GymAdComposerScreen extends StatefulWidget {
  const GymAdComposerScreen({
    super.key,
    required this.api,
    this.gymId,
    this.gymName,
  });

  final ApiClient api;

  /// The gym the ad belongs to. Null when the owner is writing from the admin
  /// panel, which is the only path now: the screen then asks which gym.
  final String? gymId;
  final String? gymName;

  @override
  State<GymAdComposerScreen> createState() => _GymAdComposerScreenState();
}

class _GymAdComposerScreenState extends State<GymAdComposerScreen> {
  final TextEditingController _headline = TextEditingController();
  final TextEditingController _offer = TextEditingController();
  final TextEditingController _ref = TextEditingController();
  AdTarget _target = AdTarget.gym;
  bool _busy = false;
  String? _error;
  late Future<List<Gym>> _gyms = widget.api.gyms();
  String? _gymId;
  String _gymName = '';

  bool get _ownerMode => widget.gymId == null;

  @override
  void initState() {
    super.initState();
    _gymId = widget.gymId;
    _gymName = widget.gymName ?? '';
    _ref.text = widget.gymId ?? '';
  }

  @override
  void dispose() {
    _headline.dispose();
    _offer.dispose();
    _ref.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final String headline = _headline.text.trim();
    final String offer = _offer.text.trim();
    if (headline.isEmpty || offer.isEmpty) {
      setState(() => _error = 'اكتب سطر الإعلان وسطر العرض');
      return;
    }
    if (_target == AdTarget.external) {
      final AdTap tap = AdTap(target: _target, ref: _ref.text.trim());
      if (!tap.isSafeUrl) {
        setState(() => _error = 'اللينك لازم يبدأ بـ https://');
        return;
      }
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final String gymId = _gymId ?? '';
    if (gymId.isEmpty) {
      setState(() => _error = 'اختار الجيم اللي الإعلان بتاعه');
      return;
    }
    try {
      final SponsoredAd created = await widget.api.createAd(
        gymId: gymId,
        headline: headline,
        offer: offer,
        target: _target,
        targetRef: _target == AdTarget.gym ? gymId : _ref.text.trim(),
      );
      if (_ownerMode) {
        // The owner writes the ad, so writing it is what puts it on the home
        // screen: thirty days, closable at any time from the same panel.
        await widget.api.activateAd(adId: created.id, days: 30);
      }
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_ownerMode
              ? 'الإعلان اتنشر على الرئيسية لمدة 30 يوم. تقدر تقفله من لوحة الإدارة.'
              : 'الإعلان اتحفظ. الإدارة بتشغّله لمدة، وبعدها يظهر للاعبين.'),
        ),
      );
      Navigator.of(context).pop(true);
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
          padding: EdgeInsets.zero,
          children: <Widget>[
            ScreenHeader(
              title: 'إعلان ممول',
              subtitle: _ownerMode
                  ? 'إنت اللي بتكتبه، وبيتشغّل على الرئيسية 30 يوم'
                  : 'بيظهر في أول الرئيسية، وبعد موافقة الإدارة',
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      _ownerMode
                          ? 'الإعلان بيكتبه فريق المنصة، مش الجيم. الكتابة بتنشره '
                              'على الرئيسية 30 يوم، وتقدر تقفله في أي وقت.'
                          : 'الإعلان بيوصل للي بيدور على جيم في منطقتك. الإدارة '
                              'بتشغّله لمدة 30 يوم افتراضيًا، وتقدر تقفله قبل ميعاده.',
                      style: AppText.caption(t, size: 13),
                    ),
                    if (_ownerMode) ...<Widget>[
                      const SizedBox(height: AppSpace.md),
                      FutureBuilder<List<Gym>>(
                        future: _gyms,
                        builder: (BuildContext context,
                            AsyncSnapshot<List<Gym>> snap) {
                          final List<Gym> gyms = snap.data ?? <Gym>[];
                          if (gyms.isEmpty) {
                            return const SizedBox.shrink();
                          }
                          _gymId ??= gyms.first.id;
                          _gymName = gyms
                              .firstWhere(
                                (Gym g) => g.id == _gymId,
                                orElse: () => gyms.first,
                              )
                              .name;
                          return Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <Widget>[
                              for (final Gym gym in gyms)
                                GestureDetector(
                                  onTap: () => setState(() {
                                    _gymId = gym.id;
                                    _gymName = gym.name;
                                    if (_target == AdTarget.gym) {
                                      _ref.text = gym.id;
                                    }
                                  }),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: _gymId == gym.id
                                          ? t.action
                                          : t.surfaceAlt,
                                      borderRadius: AppRadius.pillAll,
                                      border: Border.all(
                                        color: _gymId == gym.id
                                            ? t.action
                                            : t.border,
                                      ),
                                    ),
                                    child: Text(
                                      gym.name,
                                      style: TextStyle(
                                        color: _gymId == gym.id
                                            ? t.onAction
                                            : t.text,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                    const SizedBox(height: AppSpace.md),
                    AppTextField(
                      controller: _headline,
                      label: 'سطر الإعلان',
                    ),
                    const SizedBox(height: AppSpace.md),
                    AppTextField(
                      controller: _offer,
                      label: 'تفاصيل العرض',
                    ),
                    const SizedBox(height: AppSpace.md),
                    Text('الإعلان يودّي على',
                        style: AppText.label(t, size: 13)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (final AdTarget target in AdTarget.values)
                          GestureDetector(
                            onTap: () => setState(() {
                              _target = target;
                              _ref.text =
                                  target == AdTarget.gym ? (_gymId ?? '') : '';
                            }),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    _target == target ? t.action : t.surfaceAlt,
                                borderRadius: AppRadius.pillAll,
                                border: Border.all(
                                  color:
                                      _target == target ? t.action : t.border,
                                ),
                              ),
                              child: Text(
                                adTargetLabel(target),
                                style: TextStyle(
                                  color:
                                      _target == target ? t.onAction : t.text,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (_target != AdTarget.gym) ...<Widget>[
                      const SizedBox(height: AppSpace.md),
                      AppTextField(
                        controller: _ref,
                        label: _target == AdTarget.external
                            ? 'اللينك'
                            : 'معرف المدرب',
                      ),
                    ],
                    if (_error != null) ...<Widget>[
                      const SizedBox(height: 10),
                      Text(
                        _error!,
                        style: AppText.caption(t, size: 13).copyWith(
                          color: t.danger,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.lg,
                AppSpace.lg,
                AppSpace.lg,
                AppSpace.xxl,
              ),
              child: AppButton(
                label: _ownerMode ? 'انشره 30 يوم' : 'ابعته للإدارة',
                busy: _busy,
                onPressed: _busy ? null : _submit,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
