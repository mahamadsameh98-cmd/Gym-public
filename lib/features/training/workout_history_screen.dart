import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import 'workout_detail_screen.dart';
import '../../models/training.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

class WorkoutHistoryScreen extends StatefulWidget {
  const WorkoutHistoryScreen({super.key, required this.api});
  final ApiClient api;
  @override
  State<WorkoutHistoryScreen> createState() => _WorkoutHistoryScreenState();
}

class _WorkoutHistoryScreenState extends State<WorkoutHistoryScreen> {
  late final Future<List<WorkoutResult>> _data = _load();
  Future<List<WorkoutResult>> _load() async =>
      widget.api.workoutHistory((await widget.api.currentMember()).id);


  Widget _card(AppTokens t, String title, String body,
          {VoidCallback? onRepeat}) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: SurfaceCard(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
              Text(title, style: AppText.h2(t, size: 16)),
              const SizedBox(height: 5),
              Text(body, style: AppText.body(t)),
              if (onRepeat != null) ...<Widget>[
                const SizedBox(height: 4),
                TextButton(
                  onPressed: onRepeat,
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 32),
                    alignment: AlignmentDirectional.centerStart,
                  ),
                  child: Text(
                    'كرّر التمرين',
                    style: AppText.body(t, size: 13)
                        .copyWith(color: t.action),
                  ),
                ),
              ],
            ])),
      );

  /// The board: one block per day he trained, newest first, with the day
  /// marked when he finished a session on it. A counter that goes up tells him
  /// nothing; the point is to look back and say "I trained on these days".
  List<Widget> _board(AppTokens t, List<WorkoutResult> results) {
    final List<WorkoutResult> sorted = List<WorkoutResult>.of(results)
      ..sort((WorkoutResult a, WorkoutResult b) => b.at.compareTo(a.at));
    final Map<String, List<WorkoutResult>> byDay =
        <String, List<WorkoutResult>>{};
    for (final WorkoutResult r in sorted) {
      final DateTime d = r.at.toLocal();
      final String key = '${d.year}-${d.month}-${d.day}';
      byDay.putIfAbsent(key, () => <WorkoutResult>[]).add(r);
    }
    final List<Widget> out = <Widget>[];
    byDay.forEach((String key, List<WorkoutResult> day) {
      final DateTime d = day.first.at.toLocal();
      final bool finished = day.any((WorkoutResult r) => r.counts);
      out.add(Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                '${weekdayName(d)} · ${fullDate(d)}',
                key: Key('board-day-$key'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.label(t, size: 13).copyWith(color: t.textMuted),
              ),
            ),
            const SizedBox(width: 8),
            if (finished)
              Container(
                key: Key('board-day-done-$key'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: t.actionSoft,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  'خلصت تمرين',
                  style: AppText.caption(t, size: 13)
                      .copyWith(color: t.action),
                ),
              ),
          ],
        ),
      ));
      for (final WorkoutResult r in day) {
        out.add(_card(
            t,
            r.title,
            '${r.done.length} من ${r.total} خلصوا · '
            '${r.counts ? 'مكتمل' : (r.finished ? 'وصل للنهاية من غير تمارين مكتملة' : 'متوقف')}',
            // Only a session that came from a workout can be run again: the
            // same exercises, the same order.
            onRepeat: r.repeatable
                ? () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (BuildContext _) => WorkoutDetailScreen(
                          api: widget.api,
                          workoutId: r.workoutId,
                        ),
                      ),
                    )
                : null));
      }
    });
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final t = TokensScope.of(context);
    Widget card(String title, String body) => _card(t, title, body);
    return Scaffold(
        backgroundColor: t.background,
        body: SafeArea(
            child: FutureBuilder<List<WorkoutResult>>(
          future: _data,
          builder: (context, snap) => ListView(children: <Widget>[
            const ScreenHeader(
                title: 'سجل التمارين', subtitle: 'متسجل على الجهاز ده'),
            if (snap.hasError)
              card('السجل ما فتحش', 'ارجع وافتحه تاني.')
            else if (!snap.hasData)
              Center(child: CircularProgressIndicator(color: t.action))
            else if (snap.data!.isEmpty)
              card('مفيش تمارين متسجلة', 'ابدأ تمرين موقّت عشان يظهر هنا.')
            else ..._board(t, snap.data!),
          ]),
        )));
  }
}
