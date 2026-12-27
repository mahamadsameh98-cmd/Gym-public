import 'package:flutter/material.dart';
import '../../data/freeze_store.dart';
import '../../models/membership_freeze.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

/// The gym's own freeze offer. Draft only: no freeze is applied to a real
/// membership here, and the member side reads the same local policy.
class FreezeSettingsScreen extends StatefulWidget {
  const FreezeSettingsScreen({super.key, required this.gymId});
  final String gymId;
  @override
  State<FreezeSettingsScreen> createState() => _FreezeSettingsScreenState();
}

class _FreezeSettingsScreenState extends State<FreezeSettingsScreen> {
  final _days = TextEditingController();
  bool _offered = false, _ready = false, _busy = false;
  String? _message;
  final _store = FreezeStore();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final policy = await _store.read(widget.gymId);
    if (!mounted) return;
    setState(() {
      _offered = policy.offered;
      _days.text = policy.offered ? '${policy.maxDays}' : '';
      _ready = true;
    });
  }

  @override
  void dispose() {
    _days.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    final int? days = int.tryParse(_days.text.trim());
    if (_offered && (days == null || days < 1)) {
      setState(() => _message = 'اكتب أقصى مدة بالأيام، رقم صحيح أكبر من صفر.');
      return;
    }
    setState(() => _busy = true);
    try {
      await _store.write(widget.gymId, _offered ? days : null);
      if (mounted) {
        setState(() => _message = _offered
            ? 'التجميد اتفعّل على الجهاز، وأقصى مدة ${FreezePolicy(maxDays: days).label.replaceFirst('تجميد العضوية حتى ', '')}.'
            : 'التجميد مقفول، والعضو مش هيشوف زرار تجميد.');
      }
    } catch (_) {
      if (mounted) setState(() => _message = 'مقدرناش نحفظ إعداد التجميد.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TokensScope.of(context);
    const pad = EdgeInsets.fromLTRB(16, 0, 16, 8);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: ListView(children: <Widget>[
          const ScreenHeader(
              title: 'تجميد العضوية',
              subtitle: 'اختياري لكل جيم، وإعداد تجريبي على الجهاز'),
          Padding(
              padding: pad,
              child: SurfaceCard(
                  child: Text(
                      'لو فعّلته، العضو يشوف الاختيار وأقصى مدة قبل الاشتراك ويقدر يطلب من يوم واحد لحد الحد ده.',
                      style: AppText.body(t)))),
          if (_ready) ...<Widget>[
            Padding(
                padding: pad,
                child: SurfaceCard(
                    child: Row(children: <Widget>[
                  Expanded(
                      child: Text('الجيم بيسمح بتجميد العضوية',
                          style: AppText.body(t))),
                  Switch(
                      value: _offered,
                      onChanged: _busy
                          ? null
                          : (bool v) => setState(() => _offered = v)),
                ]))),
            if (_offered)
              Padding(
                  padding: pad,
                  child: SurfaceCard(
                      child: AppTextField(
                          controller: _days,
                          label: 'أقصى مدة تجميد بالأيام',
                          keyboardType: TextInputType.number))),
            Padding(
                padding: pad,
                child: AppButton(
                    label: 'احفظ إعداد التجميد',
                    onPressed: _save,
                    busy: _busy)),
          ],
          if (_message != null)
            Padding(
                padding: pad,
                child: SurfaceCard(
                    child: Text(_message!, style: AppText.body(t)))),
        ]),
      ),
    );
  }
}
