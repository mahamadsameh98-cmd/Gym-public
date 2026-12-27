import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/api_client.dart';
import '../../data/support_links.dart';
import '../../data/applications/applications_store.dart';
import '../../models/admin_dashboard.dart';
import '../../models/application_fields.dart';
import '../../data/location/device_location.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../util/maps_link.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

/// A member applies to be a provider, from inside the app.
///
/// Four kinds, and each is asked its own questions: a trainer's papers are not
/// a supplement company's. The application carries the signed-in account's own
/// address, so approval is what opens that account's dashboard and nobody
/// else's. Until the admin approves, the applicant stays a member: nothing here
/// promises access.
class ProviderApplicationScreen extends StatefulWidget {
  const ProviderApplicationScreen({super.key, required this.api, this.store});

  final ApiClient api;

  /// Handed in by a test; in the app it is null and the store comes from the
  /// data layer, which is Firestore once Firebase is up.
  final ApplicationsStore? store;

  @override
  State<ProviderApplicationScreen> createState() =>
      _ProviderApplicationScreenState();
}

class _ProviderApplicationScreenState extends State<ProviderApplicationScreen> {
  late final ApplicationsStore _store =
      widget.store ?? ApplicationsStore.forApp(widget.api);
  final TextEditingController _name = TextEditingController();
  final TextEditingController _area = TextEditingController();
  final TextEditingController _note = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  /// The pin read from the device, if one arrived. No coordinate is typed.
  ({double lat, double lng})? _pin;
  bool _busy = false;
  String _locationError = '';

  Future<void> _useMyLocation() async {
    final ({double lat, double lng})? fix =
        await widget.api.currentDeviceLocation();
    if (!mounted) {
      return;
    }
    setState(() {
      if (fix == null) {
        // Which step stopped it, said plainly: a refused permission, a phone
        // with location off, and a fix that timed out are three different
        // things to do something about.
        _locationError = switch (widget.api.lastLocationProblem) {
          LocationProblem.refused =>
            'الموقع مرفوض. لو غيّرت رأيك، اسمح بيه من إعدادات التطبيق.',
          LocationProblem.refusedForever =>
            'الموقع متقفل للتطبيق ده من إعدادات الموبايل. افتحه من هناك، '
                'أو كمّل من غير مكان.',
          LocationProblem.serviceOff =>
            'خدمة الموقع في الموبايل مقفولة. شغّلها وارجع دوس تاني.',
          _ => 'مقدرناش نجيب موقعك. تقدر تبعت الطلب من غير مكان، '
              'والفرع يتحط على الخريطة بعدين.',
        };
      } else {
        _pin = fix;
        _locationError = '';
      }
    });
  }
  bool _sent = false;
  String? _error;

  /// Trainer first: most of the people who will apply are people.
  ProviderKind _kind = ProviderKind.coach;
  final Map<String, TextEditingController> _answers =
      <String, TextEditingController>{};

  void _setKind(ProviderKind kind) {
    if (kind == _kind) {
      return;
    }
    for (final TextEditingController c in _answers.values) {
      c.dispose();
    }
    _answers.clear();
    setState(() => _kind = kind);
  }

  TextEditingController _answer(String key) =>
      _answers.putIfAbsent(key, () => TextEditingController());

  /// Where an applicant who is stuck goes. The link is in [SupportLinks], and
  /// the number inside it is never printed on this screen: the button opens
  /// WhatsApp and says nothing else.

  @override
  void dispose() {
    _name.dispose();
    _area.dispose();
    _note.dispose();
    _phone.dispose();

    super.dispose();
  }

  Future<void> _submit() async {
    if (_name.text.trim().isEmpty || _area.text.trim().isEmpty) {
      setState(() => _error = 'اكتب الاسم والمنطقة');
      return;
    }
    final String digits = _phone.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 10 || digits.length > 13) {
      setState(() => _error = 'اكتب رقم موبايل صحيح');
      return;
    }
    for (final ApplicationField f in ApplicationFields.forKind(_kind)) {
      if (f.required && (_answers[f.key]?.text.trim() ?? '').isEmpty) {
        setState(() => _error = 'اكتب ${f.label}');
        return;
      }
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _store.submit(
        kind: _kind,
        name: _name.text,
        area: _area.text,
        phone: digits,
        answers: <String, String>{
          for (final ApplicationField f in ApplicationFields.forKind(_kind))
            if ((_answers[f.key]?.text.trim() ?? '').isNotEmpty)
              f.key: _answers[f.key]!.text.trim(),
        },
        note: _note.text,
        lat: _pin?.lat,
        lng: _pin?.lng,
      );
      // The number he just typed is his, not the application's alone: the
      // profile reads it back, and it used to ask him for it again.
      await widget.api.updateProfile(phone: digits);
      if (!mounted) {
        return;
      }
      setState(() => _sent = true);
    } catch (e) {
      if (mounted) {
        setState(() =>
            _error = e is Exception ? '$e' : 'مش قادرين نبعت الطلب دلوقتي');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  /// The pin as a maps link, or null when no fix has been read. Nothing is
  /// invented: without a fix there is no pin at all.
  Uri? _pinUri() {
    final ({double lat, double lng})? pin = _pin;
    if (pin == null) {
      return null;
    }
    if (pin.lat.abs() > 90 || pin.lng.abs() > 180) {
      return null;
    }
    return coordinatesMapsUri(pin.lat, pin.lng);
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
            const ScreenHeader(
              title: 'قدّم للانضمام',
              subtitle: 'الطلب بيروح للإدارة، والموافقة هي اللي بتفتح لوحتك',
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: _sent ? _sentCard(t) : _form(t),
            ),
          ],
        ),
      ),
    );
  }

  Widget _form(AppTokens t) {
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'نسخة تجريبية محلية: الطلب بيروح للوحة الإدارة على نفس الجهاز، '
            'ومفيش مراجعة حقيقية ولا انضمام للمنصة.',
            style: AppText.caption(t, size: 13).copyWith(color: t.textMuted),
          ),
          const SizedBox(height: 6),
          Text(
            'اختار نوعك الأول، والأسئلة بتتغير على حسبه. بعد الموافقة، الحساب '
            'اللي باعت الطلب هو اللي بيفتح اللوحة.',
            style: AppText.caption(t, size: 13),
          ),
          const SizedBox(height: AppSpace.md),
          Text('بتقدّم كإيه؟', style: AppText.caption(t, size: 13)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final ProviderKind k in ApplicationFields.order)
                GestureDetector(
                  key: Key('apply-kind-${k.name}'),
                  onTap: () => _setKind(k),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: _kind == k ? t.tint : t.surfaceAlt,
                      borderRadius: AppRadius.pillAll,
                      border: Border.all(
                          color: _kind == k ? t.action : t.border),
                    ),
                    child: Text(k.label,
                        style: AppText.caption(t, size: 13).copyWith(
                            color: _kind == k ? t.action : t.text,
                            fontWeight: FontWeight.w600)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          AppTextField(
            key: const Key('apply-name'),
            controller: _name,
            label: ApplicationFields.nameLabel(_kind),
          ),
          const SizedBox(height: AppSpace.md),
          AppTextField(
            key: const Key('apply-area'),
            controller: _area,
            label: ApplicationFields.areaLabel(_kind),
          ),
          const SizedBox(height: AppSpace.md),
          AppTextField(
            key: const Key('apply-phone'),
            controller: _phone,
            label: 'رقم الموبايل',
            hint: '01012345678',
          ),
          for (final ApplicationField f in ApplicationFields.forKind(_kind)) ...<Widget>[
            const SizedBox(height: AppSpace.md),
            AppTextField(
              key: Key('apply-field-${f.key}'),
              controller: _answer(f.key),
              label: f.required ? '${f.label} *' : f.label,
              hint: f.hint,
              maxLines: f.lines,
              keyboardType: f.number ? TextInputType.number : null,
            ),
          ],
          const SizedBox(height: AppSpace.md),
          AppTextField(controller: _note, label: 'رخصة أو ملاحظة (اختياري)'),
          const SizedBox(height: AppSpace.md),
          // The pin comes from the device, never typed: nobody knows his own
          // coordinates. A gym's is where members walk in, so it is asked for
          // there; a trainer's or a company's is not a place members visit.
          if (_kind == ProviderKind.gym)
          AppButton(
            key: const Key('gym-application-use-location'),
            label: 'استخدم موقعي الحالي',
            arrow: false,
            expand: false,
            onPressed: _useMyLocation,
          ),
          if (_pin != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('مكان الفرع اتسجل.',
                  key: const Key('gym-application-location-set'),
                  style: AppText.meta(t, size: 13)),
            ),
          if (_locationError.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(_locationError,
                  key: const Key('gym-application-location-error'),
                  style: AppText.meta(t, size: 13)
                      .copyWith(color: t.danger)),
            ),
          const SizedBox(height: AppSpace.md),
          if (_pinUri() != null) ...<Widget>[
            const SizedBox(height: AppSpace.md),
            InkWell(
              onTap: () async =>
                  launchUrl(_pinUri()!, mode: LaunchMode.externalApplication),
              child: Row(
                children: <Widget>[
                  Icon(Icons.map_outlined, size: 16, color: t.action),
                  const SizedBox(width: 6),
                  Text('راجع النقطة على الخريطة',
                      style:
                          AppText.label(t, size: 13).copyWith(color: t.action)),
                ],
              ),
            ),
          ],
          if (SupportLinks.adminConfigured) ...<Widget>[
            const SizedBox(height: AppSpace.md),
            AppButton(
              key: const Key('apply-contact-admin'),
              label: 'تواصل مع الإدارة',
              tone: AppButtonTone.outline,
              arrow: false,
              onPressed: () => SupportLinks.openAdmin(),
            ),
          ],
          if (_error != null) ...<Widget>[
            const SizedBox(height: AppSpace.sm),
            Text(_error!,
                style: AppText.caption(t, size: 13).copyWith(color: t.danger)),
          ],
          const SizedBox(height: AppSpace.lg),
          AppButton(
            label: _busy ? 'بنبعت...' : 'ابعت الطلب',
            onPressed: _busy ? null : _submit,
          ),
        ],
      ),
    );
  }

  Widget _sentCard(AppTokens t) {
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('طلبك وصل للإدارة', style: AppText.title(t)),
          const SizedBox(height: 6),
          Text(
            'هيفضل مستني لحد ما الإدارة توافق. لحد ساعتها حسابك بيفضل حساب عضو '
            'عادي، ولوحة الجيم مش هتفتح. الطلب محفوظ على الجهاز ده بس، ودي '
            'نسخة تجريبية مش طلب انضمام حقيقي.',
            style: AppText.caption(t, size: 13),
          ),
        ],
      ),
    );
  }
}
