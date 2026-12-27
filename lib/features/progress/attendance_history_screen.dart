import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/visit.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

/// A month and its year, for the header of a calendar: ديسمبر 2026.
String monthTitle(DateTime date) {
  const List<String> months = <String>[
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];
  return '${months[date.month - 1]} ${date.year}';
}

/// Every visit inside one month, newest first.
List<Visit> visitsInMonth(List<Visit> visits, DateTime month) {
  final List<Visit> rows = visits
      .where((Visit v) =>
          v.startedAt.year == month.year && v.startedAt.month == month.month)
      .toList()
    ..sort((Visit a, Visit b) => b.startedAt.compareTo(a.startedAt));
  return rows;
}

/// The days of one month, and which of them he was in the gym.
///
/// A month is a calendar because attendance is a habit, and a habit is a shape
/// on a grid rather than a number. Every mark on it is a visit the gym recorded;
/// nothing is inferred from a gap.
class AttendanceHistoryScreen extends StatefulWidget {
  const AttendanceHistoryScreen({
    super.key,
    required this.api,
    required this.memberId,
  });

  final ApiClient api;
  final String memberId;

  @override
  State<AttendanceHistoryScreen> createState() =>
      _AttendanceHistoryScreenState();
}

class _AttendanceHistoryScreenState extends State<AttendanceHistoryScreen> {
  late final Future<List<Visit>> _visits =
      widget.api.visits(widget.memberId);

  /// The month on screen, as its first day.
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  void _step(int months) {
    setState(() {
      _month = DateTime(_month.year, _month.month + months);
    });
  }

  List<Visit> _inMonth(List<Visit> visits) => visitsInMonth(visits, _month);

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final DateTime now = DateTime.now();
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<Visit>>(
          future: _visits,
          builder: (BuildContext context, AsyncSnapshot<List<Visit>> snap) {
            final List<Visit> visits = snap.data ?? const <Visit>[];
            final List<Visit> month = _inMonth(visits);
            final int total = visits.length;
            final Visit? last = visits.isEmpty
                ? null
                : (List<Visit>.from(visits)
                      ..sort((Visit a, Visit b) =>
                          b.startedAt.compareTo(a.startedAt)))
                    .first;
            return ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.lg,
                0,
                AppSpace.lg,
                AppSpace.lg,
              ),
              children: <Widget>[
                const ScreenHeader(
                  title: 'زياراتك',
                  subtitle: 'كل مرة دخلت الجيم، من سجل الحضور',
                  premium: true,
                ),
                const SizedBox(height: AppSpace.md),
                _totals(t, month.length, total, last),
                const SizedBox(height: AppSpace.lg),
                _monthHeader(t, now),
                const SizedBox(height: AppSpace.sm),
                _calendar(t, month),
                const SizedBox(height: AppSpace.lg),
                if (month.isEmpty)
                  SurfaceCard(
                    child: Text(
                      'مفيش زيارات في الشهر ده.',
                      key: const Key('attendance-empty-month'),
                      style: AppText.meta(t, size: 13),
                    ),
                  )
                else
                  SurfaceCard(
                    key: const Key('attendance-list'),
                    child: Column(
                      children: <Widget>[
                        for (final Visit v in month) _row(t, v),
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

  Widget _totals(AppTokens t, int thisMonth, int total, Visit? last) {
    return Row(
      children: <Widget>[
        Expanded(
          child: SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('الشهر ده', style: AppText.caption(t, size: 12)),
                const SizedBox(height: 2),
                Text(
                  ltr('$thisMonth'),
                  key: const Key('attendance-month-count'),
                  style: AppText.h1(t, size: 26),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('الإجمالي', style: AppText.caption(t, size: 12)),
                const SizedBox(height: 2),
                Text(
                  ltr('$total'),
                  key: const Key('attendance-total'),
                  style: AppText.h1(t, size: 26),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('آخر زيارة', style: AppText.caption(t, size: 12)),
                const SizedBox(height: 2),
                Text(
                  last == null ? '—' : shortDate(last.startedAt),
                  key: const Key('attendance-last'),
                  style: AppText.label(t, size: 14),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _monthHeader(AppTokens t, DateTime now) {
    final bool atThisMonth =
        _month.year == now.year && _month.month == now.month;
    return Row(
      children: <Widget>[
        // Backwards in time points the way the reading goes: in a
        // right-to-left screen that is an arrow pointing right, and the one
        // pointing left is the future.
        IconButton(
          key: const Key('attendance-prev'),
          onPressed: () => _step(-1),
          icon: Transform.rotate(
            angle: 3.14159,
            child: GymIcon(GymIcons.chevron, size: 18, color: t.textMuted),
          ),
        ),
        Expanded(
          child: Text(
            monthTitle(_month),
            key: const Key('attendance-month'),
            textAlign: TextAlign.center,
            style: AppText.title(t, size: 16),
          ),
        ),
        IconButton(
          key: const Key('attendance-next'),
          // There is nothing to see in a month that has not happened.
          onPressed: atThisMonth ? null : () => _step(1),
          icon: GymIcon(GymIcons.chevron, size: 18,
              color: atThisMonth ? t.border : t.textMuted),
        ),
      ],
    );
  }

  Widget _calendar(AppTokens t, List<Visit> month) {
    final int days = DateTime(_month.year, _month.month + 1, 0).day;
    // Sunday first: the week in Egypt starts on Saturday, but the gym week he
    // reads is the one the phone shows, and DateTime.weekday is 1 for Monday.
    final int firstWeekday = DateTime(_month.year, _month.month, 1).weekday;
    final Set<int> marked = month.map((Visit v) => v.startedAt.day).toSet();
    final List<Widget> cells = <Widget>[];
    for (int i = 1; i < firstWeekday; i++) {
      cells.add(const SizedBox.shrink());
    }
    for (int day = 1; day <= days; day++) {
      final bool on = marked.contains(day);
      cells.add(Container(
        key: Key('attendance-day-$day'),
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: on ? t.action : Colors.transparent,
          shape: BoxShape.circle,
          border: on ? null : Border.all(color: t.border.withValues(alpha: 0.4)),
        ),
        alignment: Alignment.center,
        child: Text(
          ltr('$day'),
          style: AppText.meta(t, size: 11).copyWith(
            color: on ? t.onAction : t.textMuted,
          ),
        ),
      ));
    }
    return SurfaceCard(
      child: GridView.count(
        key: const Key('attendance-calendar'),
        crossAxisCount: 7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: cells,
      ),
    );
  }

  Widget _row(AppTokens t, Visit v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(v.gymName, style: AppText.label(t, size: 13)),
          ),
          Text(
            '${shortDate(v.startedAt)} · ${clockTime(v.startedAt)}',
            style: AppText.meta(t, size: 12),
          ),
        ],
      ),
    );
  }
}
