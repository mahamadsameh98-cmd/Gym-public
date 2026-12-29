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

/// Search the Egyptian food table by name, and see what a plate of it costs.
///
/// One function on this screen: find a food and read its calories. The portion
/// picker is a sheet on the row, and exclusion is one tap on that sheet, so the
/// list itself stays a list.
class FoodSearchScreen extends StatefulWidget {
  const FoodSearchScreen({super.key, this.catalog, this.exclusions});

  /// Injected by tests; the app loads the bundled asset.
  final Future<FoodCatalog>? catalog;
  final FoodExclusionStore? exclusions;

  @override
  State<FoodSearchScreen> createState() => _FoodSearchScreenState();
}

class _FoodSearchScreenState extends State<FoodSearchScreen> {
  late final Future<FoodCatalog> _catalog =
      widget.catalog ?? FoodCatalog.load();
  late final FoodExclusionStore _store =
      widget.exclusions ?? PrefsFoodExclusionStore();
  final TextEditingController _query = TextEditingController();
  Set<String> _excluded = <String>{};
  String? _category;

  @override
  void initState() {
    super.initState();
    _loadExclusions();
  }

  Future<void> _loadExclusions() async {
    final Set<String> ids = await _store.read();
    if (mounted) {
      setState(() => _excluded = ids);
    }
  }

  Future<void> _setExcluded(String id, bool excluded) async {
    final Set<String> next = Set<String>.of(_excluded);
    if (excluded) {
      next.add(id);
    } else {
      next.remove(id);
    }
    setState(() => _excluded = next);
    await _store.write(next);
  }

  @override
  void dispose() {
    _query.dispose();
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
            if (catalog == null) {
              return const Center(child: CircularProgressIndicator());
            }
            final List<FoodHit> hits = searchFoods(
              _category == null
                  ? catalog.items
                  : catalog.table.categories
                      .firstWhere((FoodCategory c) => c.id == _category)
                      .items,
              _query.text,
              excluded: _excluded,
            );
            return ListView(
              padding: const EdgeInsets.only(bottom: 40),
              children: <Widget>[
                ScreenHeader(
                  title: 'بحث الأكل',
                  subtitle: '${countLabel(catalog.items.length, 'أصناف', 'صنف', 'صنفين')} بالسعرات',
                  trailing: _excluded.isEmpty
                      ? null
                      : TextButton(
                          onPressed: _openExcludedSheet,
                          child: Text(
                            'مستبعد ${arabicDigits(_excluded.length)}',
                            style: AppText.caption(t, size: 13),
                          ),
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg,
                    0,
                    AppSpace.lg,
                    AppSpace.md,
                  ),
                  child: AppTextField(
                    controller: _query,
                    hint: 'اكتب اسم الأكل',
                    prefix: GymIcon(GymIcons.search, size: 20, color: t.textMuted),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                    children: <Widget>[
                      _categoryPill(t, null, 'الكل'),
                      for (final FoodCategory c in catalog.table.categories)
                        _categoryPill(t, c.id, c.name),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                if (_query.text.trim().isEmpty)
                  _prompt(t)
                else if (hits.isEmpty)
                  _empty(t)
                else
                  for (final FoodHit hit in hits)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.lg,
                        0,
                        AppSpace.lg,
                        AppSpace.sm,
                      ),
                      child: _resultRow(t, hit.item),
                    ),
                const SizedBox(height: AppSpace.lg),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: Text(
                    'الأرقام من USDA FoodData Central (ملكية عامة). الأسماء '
                    'والمقاييس المنزلية بتاعتنا.',
                    style: AppText.caption(t, size: 12),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _categoryPill(AppTokens t, String? id, String label) {
    final bool on = _category == id;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: AppSpace.sm),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => setState(() => _category = id),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? t.actionSoft : t.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: on ? t.action : t.border),
          ),
          child: Text(
            label,
            style: AppText.caption(t, size: 13).copyWith(
              color: on ? t.text : t.textMuted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _prompt(AppTokens t) => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.lg,
          AppSpace.xxl,
          AppSpace.lg,
          AppSpace.lg,
        ),
        child: Column(
          children: <Widget>[
            GymIcon(GymIcons.search, size: 28, color: t.textFaint),
            const SizedBox(height: AppSpace.md),
            Text(
              'اكتب اسم الأكل بالعربي، أو اسمه اللي بتقوله في البيت.',
              textAlign: TextAlign.center,
              style: AppText.body(t, size: 14).copyWith(color: t.textMuted),
            ),
          ],
        ),
      );

  Widget _empty(AppTokens t) => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.lg,
          AppSpace.xxl,
          AppSpace.lg,
          AppSpace.lg,
        ),
        child: Text(
          'مفيش صنف بالاسم ده. جرّب كلمة أقصر، أو شيل فلتر النوع.',
          textAlign: TextAlign.center,
          style: AppText.body(t, size: 14).copyWith(color: t.textMuted),
        ),
      );

  Widget _resultRow(AppTokens t, FoodItem item) {
    final FoodMeasure measure = item.measure;
    return SurfaceCard(
      padding: const EdgeInsets.all(AppSpace.md),
      onTap: () => _openItemSheet(item),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(item.name, style: AppText.label(t)),
                const SizedBox(height: 2),
                Text(
                  '${item.measureLine(measure)} · ${ltr('${plainFigure(item.kcalFor(measure))} سعرة')}',
                  style: AppText.caption(t, size: 12),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                ltr('${plainFigure(item.per100.kcal)}'),
                style: AppText.label(t).copyWith(color: t.action),
              ),
              Text('سعرة / 100 جم', style: AppText.caption(t, size: 11)),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _openItemSheet(FoodItem item) async {
    final AppTokens t = TokensScope.of(context);
    FoodMeasure chosen = item.measure;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: t.elevated,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheet) {
            final FoodMacros macros = item.per100.scaled(chosen.grams);
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(item.name, style: AppText.title(t, size: 20)),
                    const SizedBox(height: 4),
                    Text(
                      item.categoryName,
                      style: AppText.caption(t, size: 12),
                    ),
                    const SizedBox(height: AppSpace.md),
                    Wrap(
                      spacing: AppSpace.sm,
                      runSpacing: AppSpace.sm,
                      children: <Widget>[
                        for (final FoodMeasure m in item.measures)
                          ChoiceChip(
                            label: Text('${m.label} ${plainFigure(m.grams)} جم'),
                            selected: m.label == chosen.label,
                            onSelected: (_) => setSheet(() => chosen = m),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpace.md),
                    Text(
                      ltr('${plainFigure(macros.kcal)} سعرة · '
                          '${plainFigure(macros.protein)} جم بروتين · '
                          '${plainFigure(macros.fat)} جم دهون · '
                          '${plainFigure(macros.carb)} جم كارب'),
                      style: AppText.body(t, size: 14),
                    ),
                    if (item.computed && item.recipe.isNotEmpty) ...<Widget>[
                      const SizedBox(height: AppSpace.md),
                      Text(
                        'محسوب من مكوّناته:',
                        style: AppText.caption(t, size: 12),
                      ),
                      const SizedBox(height: 4),
                      for (final RecipeLine line in item.recipe.take(6))
                        Text(
                          '• ${line.name} ${plainFigure(line.grams)} جم',
                          style: AppText.caption(t, size: 12),
                        ),
                    ],
                    const SizedBox(height: AppSpace.lg),
                    AppButton(
                      label: _excluded.contains(item.id)
                          ? 'رجّعه للبحث'
                          : 'استبعده من البحث',
                      tone: AppButtonTone.outline,
                      arrow: false,
                      onPressed: () async {
                        await _setExcluded(
                            item.id, !_excluded.contains(item.id));
                        if (sheetContext.mounted) {
                          Navigator.of(sheetContext).pop();
                        }
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openExcludedSheet() async {
    final AppTokens t = TokensScope.of(context);
    final FoodCatalog? catalog = await _catalog;
    if (catalog == null || !mounted) {
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: t.elevated,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheet) {
            final List<FoodItem> rows = <FoodItem>[
              for (final String id in _excluded)
                if (catalog.table[id] != null) catalog.table[id]!,
            ];
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('اللي استبعدته', style: AppText.title(t, size: 20)),
                    const SizedBox(height: AppSpace.sm),
                    Flexible(
                      child: ListView(
                        shrinkWrap: true,
                        children: <Widget>[
                          for (final FoodItem item in rows)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(item.name, style: AppText.label(t)),
                              subtitle: Text(
                                item.categoryName,
                                style: AppText.caption(t, size: 12),
                              ),
                              trailing: TextButton(
                                onPressed: () async {
                                  await _setExcluded(item.id, false);
                                  if (sheetContext.mounted) {
                                    Navigator.of(sheetContext).pop();
                                  }
                                },
                                child: const Text('رجّعه'),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    AppButton(
                      label: 'رجّع الكل',
                      tone: AppButtonTone.ghost,
                      onPressed: () async {
                        setState(() => _excluded = <String>{});
                        await _store.write(<String>{});
                        if (sheetContext.mounted) {
                          Navigator.of(sheetContext).pop();
                        }
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
