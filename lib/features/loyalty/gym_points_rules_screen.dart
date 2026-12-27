import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../theme/app_theme.dart';
import '../../models/reward_pass.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

/// Review draft only. Production must authenticate the gym role and enforce
/// points at the verified attendance and redemption actions on the server.
class GymPointsRulesScreen extends StatefulWidget {
  const GymPointsRulesScreen({super.key, required this.gymId});
  final String gymId;
  @override
  State<GymPointsRulesScreen> createState() => _GymPointsRulesScreenState();
}

class _GymPointsRulesScreenState extends State<GymPointsRulesScreen> {
  final _points = TextEditingController(),
      _cost = TextEditingController(),
      _days = TextEditingController(),
      _count = TextEditingController();
  GymRewardStart? _start;
  bool _enabled = false, _ready = false, _busy = false, _attendance = false;
  String? _message;
  String get _key => 'gymreach.gymPoints.draft.${widget.gymId}';
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final row =
          jsonDecode(prefs.getString(_key) ?? '{}') as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _enabled = row['enabled'] == true;
        _attendance = row['attendance'] == true;
        _points.text = row['points']?.toString() ?? '';
        _cost.text = row['cost']?.toString() ?? '';
        _days.text = row['days']?.toString() ?? '';
        _count.text = row['admissions']?.toString() ?? '';
        _start = GymRewardStart.values
            .where((e) => e.name == row['start'])
            .firstOrNull;
        _ready = true;
      });
    } catch (_) {
      if (mounted)
        setState(() => _message = 'الإعدادات ما فتحتش. ارجع وافتحها تاني.');
    }
  }

  @override
  void dispose() {
    _points.dispose();
    _cost.dispose();
    _days.dispose();
    _count.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    final pts = int.tryParse(_points.text.trim());
    final days = int.tryParse(_days.text.trim());
    final count = int.tryParse(_count.text.trim());
    final cost = int.tryParse(_cost.text.trim());
    final terms = GymRewardTerms(
        pointCost: cost ?? 0,
        days: days,
        admissions: count,
        start: days == null ? null : _start);
    if (_enabled &&
        ((_attendance && (pts == null || pts <= 0)) ||
            !terms.valid ||
            (_days.text.trim().isNotEmpty && days == null) ||
            (_count.text.trim().isNotEmpty && count == null))) {
      setState(() => _message =
          'حدد تكلفة بالنقاط وحد واحد على الأقل: أيام أو دخولات. لو فيه أيام، اختار هتبدأ إمتى.');
      return;
    }
    setState(() => _busy = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setString(
          _key,
          jsonEncode({
            'enabled': _enabled,
            'attendance': _attendance,
            'points': pts,
            'cost': cost,
            'days': days,
            'admissions': count,
            'start': terms.start?.name
          }))) throw StateError('save');
      if (mounted)
        setState(() => _message = 'القواعد التجريبية اتحفظت على الجهاز.');
    } catch (_) {
      if (mounted) setState(() => _message = 'مقدرناش نحفظ القواعد.');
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
            child: ListView(children: [
          const ScreenHeader(
              title: 'نقاط الجيم',
              subtitle: 'قواعد تجريبية منفصلة عن نقاط فورما رادار'),
          Padding(
              padding: pad,
              child: SurfaceCard(
                  child: Text(
                      'الإعدادات هنا ما بتصرفش نقاط ولا بتطلع تصاريح دخول حقيقية.',
                      style: AppText.body(t)))),
          if (_ready) ...[
            Padding(
                padding: pad,
                child: SurfaceCard(
                    child: _RuleToggle(
                        label: 'فعّل نقاط الجيم',
                        value: _enabled,
                        onChanged: _busy
                            ? null
                            : (v) => setState(() => _enabled = v)))),
            if (_enabled) ...[
              const SectionHeader(title: 'النقاط بتتحسب على إيه؟'),
              Padding(
                  padding: pad,
                  child: SurfaceCard(
                      child: Column(children: [
                    _RuleToggle(
                        label: 'حضور حصة مؤكد',
                        value: _attendance,
                        onChanged: _busy
                            ? null
                            : (v) => setState(() => _attendance = v)),
                    if (_attendance)
                      AppTextField(
                          controller: _points,
                          label: 'عدد النقاط للحصة',
                          keyboardType: TextInputType.number)
                  ]))),
              const SectionHeader(title: 'مكافأة الجيم'),
              Padding(
                  padding: pad,
                  child: SurfaceCard(
                      child: Column(children: [
                    AppTextField(
                        controller: _cost,
                        label: 'سعر المكافأة بالنقاط',
                        keyboardType: TextInputType.number),
                    const SizedBox(height: 10),
                    AppTextField(
                        controller: _days,
                        label: 'مدة المكافأة بالأيام (اختياري)',
                        keyboardType: TextInputType.number),
                    const SizedBox(height: 10),
                    AppTextField(
                        controller: _count,
                        label: 'عدد الدخولات (اختياري)',
                        keyboardType: TextInputType.number),
                    const SizedBox(height: 10),
                    Text(
                        'لو حددت أيام ودخولات، التصريح يقف عند أول حد يوصل له.',
                        style: AppText.meta(t)),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<GymRewardStart>(
                        initialValue: _start,
                        decoration: const InputDecoration(
                            labelText: 'لو فيه أيام: تبدأ إمتى؟'),
                        items: const [
                          DropdownMenuItem(
                              value: GymRewardStart.redemption,
                              child: Text('لحظة الاستبدال')),
                          DropdownMenuItem(
                              value: GymRewardStart.firstAdmission,
                              child: Text('أول دخول ناجح')),
                        ],
                        onChanged: _busy
                            ? null
                            : (value) => setState(() => _start = value)),
                  ]))),
            ],
            Padding(
                padding: pad,
                child: AppButton(
                    label: 'احفظ القواعد', onPressed: _save, busy: _busy)),
          ],
          if (_message != null)
            Padding(
                padding: pad,
                child: SurfaceCard(
                    child: Text(_message!, style: AppText.body(t)))),
        ])));
  }
}

/// A switch and its label on one row. Not a ListTile: inside a coloured card
/// the tile's own ink surface is hidden, so this keeps the row plain.
class _RuleToggle extends StatelessWidget {
  const _RuleToggle({required this.label, required this.value, this.onChanged});
  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;
  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: <Widget>[
        Expanded(child: Text(label, style: AppText.body(t))),
        Switch(value: value, onChanged: onChanged),
      ]),
    );
  }
}
