import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/food_log.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/demo_note.dart';
import '../../widgets/awaiting_panel.dart';
import '../../widgets/app_button.dart';
import '../../widgets/day_strip.dart';
import '../../widgets/app_field.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

/// The weekly food log: the member writes what was actually eaten, day by day,
/// and the nutritionist reads it. Same fields as the paper sheet.
class FoodLogScreen extends StatefulWidget {
  const FoodLogScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<FoodLogScreen> createState() => _FoodLogScreenState();
}

class _FoodLogScreenState extends State<FoodLogScreen> {
  late Future<FoodLog> _log = widget.api.foodLog();
  String _day = 'السبت';
  bool _adding = false;
  bool _saving = false;
  final TextEditingController _meal = TextEditingController();
  final TextEditingController _what = TextEditingController();
  final TextEditingController _portion = TextEditingController();
  final TextEditingController _note = TextEditingController();
  final TextEditingController _kcal = TextEditingController();

  @override
  void dispose() {
    _meal.dispose();
    _what.dispose();
    _portion.dispose();
    _note.dispose();
    _kcal.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_what.text.trim().isEmpty) {
      return;
    }
    setState(() => _saving = true);
    _log = widget.api.addFoodLogEntry(
      day: _day,
      meal: _meal.text.trim().isEmpty ? 'وجبة' : _meal.text.trim(),
      what: _what.text.trim(),
      portion: _portion.text.trim(),
      note: _note.text.trim(),
      kcal: int.tryParse(_kcal.text.trim()) ?? 0,
    );
    await _log;
    if (!mounted) {
      return;
    }
    for (final TextEditingController c in <TextEditingController>[
      _meal,
      _what,
      _portion,
      _note,
      _kcal,
    ]) {
      c.clear();
    }
    setState(() {
      _saving = false;
      _adding = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<FoodLog>(
          future: _log,
          builder: (BuildContext context, AsyncSnapshot<FoodLog> snap) {
            final FoodLog? log = snap.data;
            if (log == null) {
              return AwaitingPanel(
                error: snap.hasError ? loadSentence(snap.error!) : null,
                onRetry: () => setState(() {
                  _log = widget.api.foodLog();
                }),
              );
            }
            final List<FoodLogEntry> entries = log.on(_day);
            return ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                const DemoNote(),
                ScreenHeader(
                  title: 'سجل الأكل',
                  subtitle: '${log.weekLabel} · إنت اللي بتكتبه',
                ),
                DayStrip(
                  labels: log.days,
                  selected: log.days.indexOf(_day),
                  onSelect: (int i) => setState(() => _day = log.days[i]),
                ),
                SectionHeader(title: 'يوم $_day', meta: _count(entries.length)),
                if (entries.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      0,
                      AppSpace.lg,
                      AppSpace.md,
                    ),
                    child: SurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            overTarget(log.totalOn(_day), log.targetKcal),
                            style: AppText.h1(t, size: 20),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'سعرة في $_day من هدف الخطة',
                            style: AppText.caption(t, size: 13),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (entries.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      0,
                      AppSpace.lg,
                      AppSpace.md,
                    ),
                    child: Text(
                      'مفيش حاجة متسجلة في اليوم ده. سجّل أول وجبة عشان '
                      'الأخصائي يشوفها قبل المكالمة.',
                      style: AppText.meta(t, size: 13),
                    ),
                  )
                else
                  for (final FoodLogEntry e in entries)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.lg,
                        0,
                        AppSpace.lg,
                        AppSpace.md,
                      ),
                      child: SurfaceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: <Widget>[
                                Text(e.meal, style: AppText.label(t, size: 13)),
                                Tag(label: e.portion, tone: TagTone.neutral),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(e.what, style: AppText.body(t, size: 13)),
                            if (e.note.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 4),
                              Text(e.note,
                                  style: AppText.caption(t, size: 13)),
                            ],
                          ],
                        ),
                      ),
                    ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg,
                    0,
                    AppSpace.lg,
                    AppSpace.xxl,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (!_adding)
                        AppButton(
                          label: 'ضيف وجبة في $_day',
                          onPressed: () => setState(() => _adding = true),
                        )
                      else ...<Widget>[
                        AppTextField(
                          controller: _meal,
                          label: 'الوجبة',
                          hint: 'فطار، غدا، سناك',
                        ),
                        const SizedBox(height: AppSpace.md),
                        AppTextField(
                          controller: _what,
                          label: 'أكلت إيه',
                          hint: 'فراخ مشوية ورز وسلطة',
                        ),
                        const SizedBox(height: AppSpace.md),
                        AppTextField(
                          controller: _portion,
                          label: 'الكمية',
                          hint: 'طبق متوسط',
                        ),
                        const SizedBox(height: AppSpace.md),
                        AppTextField(
                          controller: _kcal,
                          label: 'السعرات (اختياري)',
                          hint: '420',
                          keyboardType: const TextInputType.numberWithOptions(),
                        ),
                        const SizedBox(height: AppSpace.md),
                        AppTextField(
                          controller: _note,
                          label: 'ملاحظة (اختياري)',
                          hint: 'خرجت عن الخطة؟ اكتبها هنا',
                        ),
                        const SizedBox(height: AppSpace.md),
                        AppButton(
                          label: 'سجّل الوجبة',
                          busy: _saving,
                          onPressed: _saving ? null : _save,
                        ),
                        const SizedBox(height: AppSpace.sm),
                        Text(
                          'السجل بيتبعت لأخصائي التغذية مع القياسات قبل المكالمة.',
                          style: AppText.meta(t, size: 13),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// "وجبة" / "وجبتين" / "3 وجبات": the count says what it counts.
String _count(int n) {
  if (n == 1) {
    return 'وجبة';
  }
  if (n == 2) {
    return 'وجبتين';
  }
  return '$n وجبات';
}
