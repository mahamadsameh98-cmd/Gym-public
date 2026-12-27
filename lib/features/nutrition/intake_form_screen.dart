import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/nutrition_follow_up.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/demo_note.dart';
import '../../widgets/awaiting_panel.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

/// The intake, filled once. The first four facts come from the profile and are
/// shown, not asked: they were collected in onboarding because the calorie
/// target already needed them.
class IntakeFormScreen extends StatefulWidget {
  const IntakeFormScreen({super.key, required this.api, this.memberId = 'me'});

  final ApiClient api;
  final String memberId;

  @override
  State<IntakeFormScreen> createState() => _IntakeFormScreenState();
}

class _IntakeFormScreenState extends State<IntakeFormScreen> {
  IntakeForm? _form;
  bool _loaded = false;
  bool _busy = false;
  String _goal = '';
  String _activity = '';
  int _meals = 3;
  final Set<String> _conditions = <String>{};
  bool _moreConditions = false;
  final TextEditingController _other = TextEditingController();
  final TextEditingController _notes = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _other.dispose();
    _notes.dispose();
    super.dispose();
  }

  /// Why the form is not here, when it is not: a refusal and a slow answer
  /// both leave it null.
  String? _error;

  Future<void> _load() async {
    if (_error != null && mounted) {
      setState(() => _error = null);
    }
    try {
      await _loadOnce();
    } catch (error) {
      if (mounted) {
        setState(() => _error = loadSentence(error));
      }
    }
  }

  Future<void> _loadOnce() async {
    final IntakeForm? f = await widget.api.intake(
      memberId: widget.memberId,
      as: Actor.member,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _form = f;
      _loaded = true;
      if (f != null) {
        _goal = f.goal;
        _activity = f.activity;
        _meals = f.mealsPerDay;
        _conditions
          ..clear()
          ..addAll(f.conditions);
        _other.text = f.otherCondition;
        _notes.text = f.notes;
      }
    });
  }

  Future<void> _submit() async {
    final IntakeForm f = _form!;
    setState(() => _busy = true);
    try {
      final IntakeForm saved = await widget.api.submitIntake(
        f.copyWith(
          goal: _goal,
          activity: _activity,
          mealsPerDay: _meals,
          conditions: _conditions.toList(),
          otherCondition: _other.text.trim(),
          notes: _notes.text.trim(),
        ),
        as: Actor.member,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _form = saved;
        _busy = false;
      });
    } on PermissionDenied catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: !_loaded
            ? AwaitingPanel(error: _error, onRetry: _load)
            : _form == null
                ? _closed(t)
                : ListView(
                    padding: EdgeInsets.zero,
                    children: <Widget>[
                      const DemoNote(),
                      ScreenHeader(
                        title: 'استمارة التغذية',
                        subtitle: _form!.submitted
                            ? 'وصلت للأخصائي'
                            : 'مرة واحدة، وبتفضل معاك',
                      ),
                      if (_form!.submitted) _summary(t) else ..._fields(t),
                    ],
                  ),
      ),
    );
  }

  Widget _closed(AppTokens t) {
    return ListView(
      padding: EdgeInsets.zero,
      children: <Widget>[
        const ScreenHeader(title: 'استمارة التغذية'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
          child: SurfaceCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // The copy says the form is not open yet; a padlock would read
                // as a paid feature instead.
                Expanded(
                  child: Text(
                    'الأخصائي لسه ما فتحش الاستمارة. أول ما يفتحها هتلاقيها هنا.',
                    style: AppText.caption(t, size: 13),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _fields(AppTokens t) {
    return <Widget>[
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        child: SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const MiniLabel('من ملفك'),
              const SizedBox(height: AppSpace.sm),
              KeyValueRow(label: 'الاسم', value: _form!.memberName),
              KeyValueRow(label: 'السن', value: '${_form!.ageYears} سنة'),
              KeyValueRow(label: 'النوع', value: _form!.sex),
              KeyValueRow(label: 'الطول', value: '${_form!.heightCm} سم'),
              KeyValueRow(label: 'الوزن', value: '${_form!.weightKg} كجم'),
              const SizedBox(height: 4),
              Text(
                'البيانات دي جاية من ملفك، فمش هنسألك عنها تاني.',
                style: AppText.meta(t, size: 13),
              ),
            ],
          ),
        ),
      ),
      const SectionHeader(title: 'هدفك'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final String g in const <String>['تنشيف', 'تضخيم', 'ثبات'])
              _chip(t, g, _goal == g, () => setState(() => _goal = g)),
          ],
        ),
      ),
      const SectionHeader(title: 'حركتك في اليوم'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final String a in intakeActivityLevels)
              _chip(t, a, _activity == a, () => setState(() => _activity = a)),
          ],
        ),
      ),
      const SectionHeader(title: 'وجبات في اليوم'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final int n in const <int>[3, 4, 5])
              _chip(t, '${arabicDigits(n)} وجبات', _meals == n,
                  () => setState(() => _meals = n)),
          ],
        ),
      ),
      const SectionHeader(title: 'حالات صحية'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final String c in _visibleConditions)
              _chip(t, c, _conditions.contains(c), () {
                setState(() {
                  if (!_conditions.remove(c)) {
                    _conditions.add(c);
                  }
                });
              }),
            _chip(
              t,
              _moreConditions ? 'حاجات تانية ▲' : 'حاجات تانية ▼',
              false,
              () => setState(() => _moreConditions = !_moreConditions),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.lg,
          AppSpace.md,
          AppSpace.lg,
          0,
        ),
        child: AppTextField(
          controller: _other,
          label: 'أخرى',
          hint: 'لو عندك حاجة مش في اللستة، اكتبها هنا',
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.lg,
          AppSpace.md,
          AppSpace.lg,
          0,
        ),
        child: AppTextField(
          controller: _notes,
          label: 'ملاحظات',
          hint: 'أي حاجة تحب الأخصائي يعرفها',
          maxLines: 4,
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
          label: 'ابعت الاستمارة',
          busy: _busy,
          // Nothing to send before the two answers the plan is built on.
          onPressed: _goal.isEmpty || _activity.isEmpty ? null : _submit,
        ),
      ),
    ];
  }

  Widget _summary(AppTokens t) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
      child: SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Text('استمارتك', style: AppText.h2(t, size: 16)),
                const Spacer(),
                const Tag(label: 'خلصت', tone: TagTone.action),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            KeyValueRow(label: 'الهدف', value: _form!.goal),
            KeyValueRow(label: 'الحركة', value: _form!.activity),
            KeyValueRow(
              label: 'الوجبات',
              value: '${arabicDigits(_form!.mealsPerDay)} في اليوم',
            ),
            KeyValueRow(
              label: 'حالات',
              value: <String>[
                ..._form!.conditions,
                if (_form!.otherCondition.isNotEmpty) _form!.otherCondition,
              ].join('، '),
            ),
            if (_form!.notes.isNotEmpty)
              KeyValueRow(label: 'ملاحظات', value: _form!.notes),
            const SizedBox(height: AppSpace.sm),
            Text(
              'مش هتتسأل تاني. لو حاجة اتغيرت، الأخصائي هي اللي بتعدّلها معاك.',
              style: AppText.meta(t, size: 13),
            ),
          ],
        ),
      ),
    );
  }

  /// The primary eight, plus anything ticked from the longer list so a chosen
  /// condition never disappears when the expander is closed, plus the rest
  /// once it is open.
  List<String> get _visibleConditions {
    final bool female = _form?.sex == 'أنثى';
    final List<String> more = <String>[
      if (female) pcosCondition,
      ...intakeConditionsMore,
    ];
    return <String>[
      ...intakeConditionsPrimary,
      if (_moreConditions) ...more else ...more.where(_conditions.contains),
    ];
  }

  Widget _chip(AppTokens t, String label, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? t.action : t.surfaceAlt,
          borderRadius: AppRadius.pillAll,
          border: Border.all(color: selected ? t.action : t.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? t.onAction : t.text,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
