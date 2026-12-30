import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import 'food_catalog.dart';
import 'food_exclusions.dart';
import 'food_item.dart';
import 'food_search.dart';
import 'meal_log.dart';

/// Today's food, counted as it is logged.
///
/// One screen with two halves: the search at the top, the day's rows under it.
/// A row's «+» logs it at the grams in the field, or at 100 g when the field is
/// empty, because a member who has not weighed anything still wants the number
/// per 100 g he can read off a packet.
class MealLogScreen extends StatefulWidget {
  const MealLogScreen({
    super.key,
    required this.memberId,
    this.catalog,
    this.exclusions,
    this.store,
  });

  final String memberId;
  final Future<FoodCatalog>? catalog;
  final FoodExclusionStore? exclusions;
  final MealLogStore? store;

  @override
  State<MealLogScreen> createState() => _MealLogScreenState();
}

class _MealLogScreenState extends State<MealLogScreen> {
  late final Future<FoodCatalog> _catalog =
      widget.catalog ?? FoodCatalog.load();
  late final FoodExclusionStore _exclusions =
      widget.exclusions ?? PrefsFoodExclusionStore();
  late final MealLogStore _store = widget.store ?? PrefsMealLogStore();

  final TextEditingController _query = TextEditingController();
  final TextEditingController _grams = TextEditingController();
  Set<String> _excluded = <String>{};
  List<MealLogEntry> _entries = <MealLogEntry>[];
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final Set<String> excluded = await _exclusions.read();
    final List<MealLogEntry> entries = await _store.read(widget.memberId);
    if (mounted) {
      setState(() {
        _excluded = excluded;
        _entries = entries;
        _ready = true;
      });
    }
  }

  /// The grams the member typed, or 100 when he left it empty.
  double get _portionGrams {
    final double? typed = double.tryParse(_grams.text.trim());
    if (typed == null || typed <= 0) {
      return 100;
    }
    return typed > 5000 ? 5000 : typed;
  }

  Future<void> _log(FoodItem item, {double? grams}) async {
    final MealLogEntry entry = MealLogEntry(
      id: 'ml-${DateTime.now().microsecondsSinceEpoch}',
      foodId: item.id,
      grams: grams ?? _portionGrams,
      at: DateTime.now(),
    );
    await _store.add(widget.memberId, entry);
    if (!mounted) {
      return;
    }
    setState(() => _entries = <MealLogEntry>[..._entries, entry]);
  }

  Future<void> _remove(MealLogEntry entry) async {
    await _store.remove(widget.memberId, entry.id);
    if (!mounted) {
      return;
    }
    setState(() => _entries = <MealLogEntry>[
          for (final MealLogEntry e in _entries)
            if (e.id != entry.id) e,
        ]);
  }

  @override
  void dispose() {
    _query.dispose();
    _grams.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<FoodCatalog>(
          future: _catalog,
          builder: (BuildContext context, AsyncSnapshot<FoodCatalog> snap) {
            final FoodCatalog? catalog = snap.data;
            if (catalog == null || !_ready) {
              return const Center(child: CircularProgressIndicator());
            }
            final MealLogDay day = todayFrom(
              entries: _entries,
              table: catalog.table,
            );
            final List<FoodHit> hits = searchFoods(
              catalog.items,
              _query.text,
              excluded: _excluded,
              limit: 20,
            );
            return ListView(
              padding: const EdgeInsets.only(bottom: 40),
              children: <Widget>[
                ScreenHeader(
                  title: 'سجل الأكل',
                  subtitle: 'النهاردة · ${arabicDigits(day.rows.length)} صنف',
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg,
                    0,
                    AppSpace.lg,
                    AppSpace.sm,
                  ),
                  child: AppTextField(
                    controller: _query,
                    hint: 'دوّر على الأكل بالعربي أو الإنجليزي',
                    prefix: GymIcon(GymIcons.search, size: 20, color: t.textMuted),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: AppTextField(
                    controller: _grams,
                    hint: 'الجرام (اختياري) — فاضي يعني 100 جم',
                    keyboardType: TextInputType.number,
                    textDirection: TextDirection.ltr,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                if (_query.text.trim().isNotEmpty)
                  for (final FoodHit hit in hits)
                    _resultRow(t, hit.item)
                else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      0,
                      AppSpace.lg,
                      AppSpace.sm,
                    ),
                    child: Text(
                      'اكتب اسم الأكل عشان تلاقيه وتضيفه بضغطة.',
                      style: AppText.caption(t, size: 12),
                    ),
                  ),
                SectionHeader(
                  title: 'وجبات النهاردة',
                  meta: ltr('${plainFigure(day.kcal)} سعرة'),
                ),
                if (day.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.lg),
                    child: Text(
                      'مفيش حاجة مسجّلة النهاردة. دوّر فوق ودوس + على اللي '
                      'أكلته.',
                      style: AppText.caption(t, size: 13),
                    ),
                  )
                else ...<Widget>[
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                    child: SurfaceCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.lg,
                        vertical: AppSpace.sm,
                      ),
                      child: Column(
                        children: <Widget>[
                          for (final LoggedFood row in day.rows)
                            _loggedRow(t, row),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                    child: _totalCard(t, day),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _resultRow(AppTokens t, FoodItem item) {
    final double grams = _portionGrams;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        0,
        AppSpace.lg,
        AppSpace.sm,
      ),
      child: SurfaceCard(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(item.name, style: AppText.label(t)),
                  if (item.nameEn.isNotEmpty)
                    Text(
                      item.nameEn,
                      textDirection: TextDirection.ltr,
                      style: AppText.caption(t, size: 11),
                    ),
                  Text(
                    ltr('${plainFigure(item.per100.scaled(grams).kcal)} سعرة '
                        'لكل ${plainFigure(grams)} جم'),
                    style: AppText.caption(t, size: 12),
                  ),
                ],
              ),
            ),
            IconButton(
              key: Key('log-${item.id}'),
              tooltip: 'سجّله كوجبة',
              onPressed: () => _log(item),
              // The GymIcons set has no plus and no cross: the two glyphs that
              // only exist as controls, not as identity, stay Material.
              icon: Icon(Icons.add, size: 20, color: t.action),
            ),
          ],
        ),
      ),
    );
  }

  Widget _loggedRow(AppTokens t, LoggedFood row) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(row.item.name, style: AppText.body(t, size: 14)),
                Text(
                  ltr('${plainFigure(row.entry.grams)} جم · '
                      '${plainFigure(row.kcal)} سعرة'),
                  style: AppText.caption(t, size: 12),
                ),
              ],
            ),
          ),
          IconButton(
            key: Key('remove-${row.entry.id}'),
            tooltip: 'شيله',
            onPressed: () => _remove(row.entry),
            icon: Icon(Icons.close, size: 18, color: t.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _totalCard(AppTokens t, MealLogDay day) {
    final FoodMacros m = day.macros;
    return SurfaceCard(
      padding: const EdgeInsets.all(AppSpace.lg),
      highlighted: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text('إجمالي النهاردة', style: AppText.label(t)),
              const Spacer(),
              Text(
                ltr('${plainFigure(m.kcal)} سعرة'),
                style: AppText.label(t).copyWith(color: t.action),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            ltr('بروتين ${plainFigure(m.protein)} جم · '
                'دهون ${plainFigure(m.fat)} جم · '
                'كارب ${plainFigure(m.carb)} جم'),
            style: AppText.caption(t, size: 12),
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            'ده سجل النهاردة بس، والأرقام من جدول الأكل. لو صنف اتسجّل غلط، '
            'امسحه وسجّله تاني.',
            style: AppText.caption(t, size: 12),
          ),
        ],
      ),
    );
  }
}
