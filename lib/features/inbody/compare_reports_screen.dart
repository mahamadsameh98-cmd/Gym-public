import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/inbody.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

/// One line of a comparison: a number that is in at least one of the two
/// readings, what each says, and the difference between them.
class CompareRow {
  const CompareRow({
    required this.field,
    required this.older,
    required this.newer,
  });

  final InBodyField field;

  /// Null when the older report did not print this number.
  final double? older;

  /// Null when the newer report did not print it.
  final double? newer;

  /// The difference, only when both sides have a number. A change from nothing
  /// is not a change.
  double? get change => older == null || newer == null ? null : newer! - older!;

  bool get onlyNewer => older == null && newer != null;
  bool get onlyOlder => newer == null && older != null;
}

/// Every field either reading carries, in the order the enum names them.
List<CompareRow> compareReadings(InBodyReading older, InBodyReading newer) {
  final List<CompareRow> rows = <CompareRow>[];
  for (final InBodyField field in InBodyField.values) {
    final double? a = older.of(field);
    final double? b = newer.of(field);
    if (a == null && b == null) {
      continue;
    }
    rows.add(CompareRow(field: field, older: a, newer: b));
  }
  return rows;
}

/// Two readings side by side, and the difference between them.
///
/// The two are picked from his own readings, newest two by default. A number
/// that one report printed and the other did not is shown as missing on that
/// side rather than as zero, because a change from nothing is not a change.
class CompareReportsScreen extends StatefulWidget {
  const CompareReportsScreen({
    super.key,
    required this.api,
    required this.memberId,
  });

  final ApiClient api;
  final String memberId;

  @override
  State<CompareReportsScreen> createState() => _CompareReportsScreenState();
}

class _CompareReportsScreenState extends State<CompareReportsScreen> {
  late final Future<List<InBodyReading>> _rows =
      widget.api.inBodyReadings(widget.memberId);

  /// The two chosen readings, by id. Null until the list arrives and the
  /// newest two are picked.
  String? _olderId;
  String? _newerId;

  List<InBodyReading> _newestFirst(List<InBodyReading> rows) {
    final List<InBodyReading> sorted = List<InBodyReading>.from(rows);
    sorted.sort((InBodyReading a, InBodyReading b) => b.at.compareTo(a.at));
    return sorted;
  }

  InBodyReading? _byId(List<InBodyReading> rows, String? id) {
    if (id == null) {
      return null;
    }
    for (final InBodyReading r in rows) {
      if (r.id == id) {
        return r;
      }
    }
    return null;
  }

  Future<void> _pick(List<InBodyReading> rows, {required bool older}) async {
    final InBodyReading? picked = await showModalBottomSheet<InBodyReading>(
      context: context,
      backgroundColor: TokensScope.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
      ),
      builder: (BuildContext sheet) => _PickSheet(rows: _newestFirst(rows)),
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      if (older) {
        _olderId = picked.id;
      } else {
        _newerId = picked.id;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<InBodyReading>>(
          future: _rows,
          builder: (BuildContext context,
              AsyncSnapshot<List<InBodyReading>> snap) {
            final List<InBodyReading> rows = snap.data ?? const <InBodyReading>[];
            final List<InBodyReading> newest = _newestFirst(rows);
            // The newest two are the pair he almost always means.
            if (_newerId == null && newest.isNotEmpty) {
              _newerId = newest.first.id;
            }
            if (_olderId == null && newest.length > 1) {
              _olderId = newest[1].id;
            }
            final InBodyReading? newer = _byId(rows, _newerId);
            final InBodyReading? older = _byId(rows, _olderId);
            return ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.lg,
                0,
                AppSpace.lg,
                AppSpace.lg,
              ),
              children: <Widget>[
                const ScreenHeader(
                  title: 'قارن قرايتين',
                  subtitle: 'الفرق بين قراية وقراية، من قراءاتك أنت',
                  premium: true,
                ),
                const SizedBox(height: AppSpace.md),
                if (newest.length < 2)
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('محتاج قرايتين', style: AppText.title(t, size: 16)),
                        const SizedBox(height: 4),
                        Text(
                          'المقارنة محتاجة قرايتين على الأقل. '
                          'اقرا تقرير تاني وأرجع هنا.',
                          key: const Key('compare-needs-two'),
                          style: AppText.meta(t, size: 13),
                        ),
                      ],
                    ),
                  )
                else ...<Widget>[
                  _pickRow(
                    t,
                    label: 'القراية القديمة',
                    reading: older,
                    key: const Key('compare-pick-older'),
                    onTap: () => _pick(rows, older: true),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  _pickRow(
                    t,
                    label: 'القراية الجديدة',
                    reading: newer,
                    key: const Key('compare-pick-newer'),
                    onTap: () => _pick(rows, older: false),
                  ),
                  const SizedBox(height: AppSpace.lg),
                  if (older != null && newer != null)
                    if (older.id == newer.id)
                      SurfaceCard(
                        child: Text(
                          'اخترت نفس القراية مرتين. اختار قرايتين مختلفتين '
                          'عشان تشوف الفرق.',
                          key: const Key('compare-same'),
                          style: AppText.meta(t, size: 13),
                        ),
                      )
                    else ...<Widget>[
                      SurfaceCard(
                        key: const Key('compare-table'),
                        child: Column(
                          children: <Widget>[
                            for (final CompareRow row
                                in compareReadings(older, newer))
                              _row(t, row),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpace.md),
                      Text(
                        'الفرق محسوب بين القرايتين اللي فوق. الرقم اللي مش في '
                        'قراية بيبان ناقص، مش صفر.',
                        style: AppText.meta(t, size: 12),
                      ),
                    ],
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _pickRow(
    AppTokens t, {
    required String label,
    required InBodyReading? reading,
    required Key key,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      borderRadius: AppRadius.cardAll,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.md,
          vertical: AppSpace.md,
        ),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: AppRadius.cardAll,
          border: Border.all(color: t.border),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(label, style: AppText.meta(t, size: 12)),
                  const SizedBox(height: 2),
                  Text(
                    reading == null ? 'اختار قراية' : fullDate(reading.at),
                    style: AppText.label(t, size: 14),
                  ),
                ],
              ),
            ),
            GymIcon(GymIcons.chevron, size: 16, color: t.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _row(AppTokens t, CompareRow row) {
    final double? change = row.change;
    final bool up = (change ?? 0) > 0;
    final bool flat = change != null && change.abs() < 0.05;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 4,
            child: Text(row.field.label, style: AppText.label(t, size: 13)),
          ),
          Expanded(
            flex: 3,
            child: Text(
              row.older == null ? '—' : _num(row.older!),
              textAlign: TextAlign.center,
              style: AppText.meta(t, size: 13),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              row.newer == null ? '—' : _num(row.newer!),
              textAlign: TextAlign.center,
              style: AppText.label(t, size: 13),
            ),
          ),
          Expanded(
            flex: 4,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                if (row.onlyNewer)
                  Text('جديدة', style: AppText.meta(t, size: 12))
                else if (row.onlyOlder)
                  Text('مش في الجديدة', style: AppText.meta(t, size: 12))
                else if (change != null) ...<Widget>[
                  Icon(
                    flat
                        ? Icons.remove
                        : (up ? Icons.arrow_upward : Icons.arrow_downward),
                    size: 13,
                    color: t.textMuted,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    flat ? 'زيها' : _num(change.abs()),
                    key: Key('compare-change-${row.field.name}'),
                    style: AppText.meta(t, size: 12),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The list of readings to pick from: the date, and the weight so two reports
/// from the same week can be told apart.
class _PickSheet extends StatelessWidget {
  const _PickSheet({required this.rows});

  final List<InBodyReading> rows;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return SafeArea(
      top: false,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpace.lg, 0, AppSpace.lg, AppSpace.sm),
            child: Text('اختار القراية', style: AppText.title(t, size: 16)),
          ),
          for (final InBodyReading r in rows)
            ListTile(
              key: Key('compare-option-${r.id}'),
              title: Text(fullDate(r.at), style: AppText.label(t, size: 14)),
              subtitle: Text(
                r.of(InBodyField.weight) == null
                    ? 'من غير وزن'
                    : 'الوزن ${_num(r.of(InBodyField.weight)!)} كجم',
                style: AppText.meta(t, size: 12),
              ),
              onTap: () => Navigator.of(context).pop(r),
            ),
        ],
      ),
    );
  }
}

/// One decimal at most, and no trailing zero: a report that printed 78.4 did
/// not print 78.40.
String _num(double v) {
  final String s = v.toStringAsFixed(1);
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
}
