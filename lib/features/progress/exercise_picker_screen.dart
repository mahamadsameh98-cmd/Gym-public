import 'package:flutter/material.dart';

import '../../models/exercise_catalog.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import 'exercise_thumb.dart';

/// The library, filtered to what he is looking for.
///
/// Choosing an exercise adds it to his list and marks it, so he can pick
/// several without leaving the page. Nothing here is a record yet: a chosen
/// exercise sits on his list with no number until he logs one.
class ExercisePickerScreen extends StatefulWidget {
  const ExercisePickerScreen({
    super.key,
    required this.catalog,
    required this.selected,
    required this.onSelect,
  });

  final List<CatalogExercise> catalog;
  final Set<int> selected;
  final Future<void> Function(int exerciseId) onSelect;

  @override
  State<ExercisePickerScreen> createState() => _ExercisePickerScreenState();
}

class _ExercisePickerScreenState extends State<ExercisePickerScreen> {
  final TextEditingController _search = TextEditingController();
  late final Set<int> _selected = <int>{...widget.selected};
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(CatalogExercise e) {
    final String q = _query.trim().toLowerCase();
    if (q.isEmpty) {
      return true;
    }
    return e.name.contains(q) || e.nameEn.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final List<CatalogExercise> shown =
        widget.catalog.where(_matches).toList(growable: false);
    final List<Widget> rows = <Widget>[];
    for (final ExerciseGroup group in ExerciseGroup.values) {
      final List<CatalogExercise> inGroup = <CatalogExercise>[
        for (final CatalogExercise e in shown)
          if (e.group == group) e,
      ];
      if (inGroup.isEmpty) {
        continue;
      }
      rows.add(Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpace.lg, AppSpace.md, AppSpace.lg, AppSpace.sm),
        child: Text(
          '${group.ar} · ${inGroup.length}',
          key: Key('picker-group-${group.key}'),
          style: AppText.label(t, size: 13).copyWith(color: t.textMuted),
        ),
      ));
      for (final CatalogExercise e in inGroup) {
        rows.add(_row(t, e));
      }
    }
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            ScreenHeader(
              title: 'إضافة تمرين',
              subtitle: 'من مكتبة التمارين، بالاسم أو بالمجموعة',
              trailing: TextButton(
                key: const Key('picker-done'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text('تم',
                    style: AppText.label(t, size: 14)
                        .copyWith(color: t.action)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
              child: TextField(
                key: const Key('picker-search'),
                controller: _search,
                onChanged: (String value) => setState(() => _query = value),
                decoration: const InputDecoration(
                  hintText: 'دوّر على اسم التمرين',
                  prefixIcon: Icon(Icons.search, size: 20),
                ),
              ),
            ),
            Expanded(
              child: shown.isEmpty
                  ? Center(
                      child: Text(
                        'مفيش تمرين بالاسم ده',
                        key: const Key('picker-empty'),
                        style: AppText.title(t, size: 16),
                      ),
                    )
                  : ListView(
                      key: const Key('picker-list'),
                      padding: const EdgeInsets.only(bottom: AppSpace.xl),
                      children: rows,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(AppTokens t, CatalogExercise e) {
    final bool added = _selected.contains(e.id);
    return Padding(
      padding:
          const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
      child: SurfaceCard(
        key: Key('picker-item-${e.id}'),
        padding: const EdgeInsets.all(AppSpace.md),
        onTap: added
            ? null
            : () async {
                await widget.onSelect(e.id);
                if (mounted) {
                  setState(() => _selected.add(e.id));
                }
              },
        child: Row(
          children: <Widget>[
            ExerciseThumb(
              path: e.image,
              size: 48,
              keyPrefix: 'picker-image-${e.id}',
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(e.name, style: AppText.label(t, size: 15)),
                  const SizedBox(height: 2),
                  Text(
                    // The library's own English name, small, under the Arabic.
                    e.nameEn,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption(t, size: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            if (added)
              Container(
                key: Key('picker-added-${e.id}'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: t.actionSoft,
                  borderRadius: BorderRadius.circular(AppRadius.button),
                ),
                child: Text('مضاف',
                    style: AppText.caption(t, size: 12)
                        .copyWith(color: t.action)),
              )
            else
              Text('إضافة',
                  style: AppText.label(t, size: 13).copyWith(color: t.action)),
          ],
        ),
      ),
    );
  }
}
