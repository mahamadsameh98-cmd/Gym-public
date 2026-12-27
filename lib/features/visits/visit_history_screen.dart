import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/member.dart';
import '../../models/visit.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import 'rating_screen.dart';

/// "زياراتي": every visit with its date, the gym, how long it lasted and the
/// rating if one was given. Tapping a row that has no rating opens the rating
/// screen, so the stat on home has somewhere real to go.
class VisitHistoryScreen extends StatefulWidget {
  const VisitHistoryScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<VisitHistoryScreen> createState() => _VisitHistoryScreenState();
}

class _VisitHistoryScreenState extends State<VisitHistoryScreen> {
  late Future<List<Visit>> _visits = _load();

  Future<List<Visit>> _load() async {
    final Member member = await widget.api.currentMember();
    return widget.api.visits(member.id);
  }

  Future<void> _rate(Visit visit) async {
    final bool? saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (BuildContext context) =>
            RatingScreen(api: widget.api, visit: visit),
      ),
    );
    if (saved == true && mounted) {
      setState(() => _visits = _load());
    }
  }

  static const List<String> _months = <String>[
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

  String _date(DateTime d) => '${d.day} ${_months[d.month - 1]} · ${_clock(d)}';

  String _clock(DateTime d) {
    final int hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final String minute = d.minute.toString().padLeft(2, '0');
    return '$hour:$minute ${d.hour < 12 ? 'ص' : 'م'}';
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<Visit>>(
          future: _visits,
          builder: (BuildContext context, AsyncSnapshot<List<Visit>> snap) {
            final List<Visit>? visits = snap.data;
            if (visits == null) {
              return Center(child: CircularProgressIndicator(color: t.action));
            }
            final int minutes =
                visits.fold<int>(0, (int sum, Visit v) => sum + v.minutes);
            return ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                ScreenHeader(
                  title: 'زياراتي',
                  subtitle: '${visits.length} زيارة · ${minutes ~/ 60} ساعة',
                ),
                if (visits.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(AppSpace.lg),
                    child: Text(
                      'مفيش زيارات متسجلة لسه.',
                      style: AppText.caption(t, size: 13),
                    ),
                  ),
                ...visits.map(
                  (Visit visit) => Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      0,
                      AppSpace.lg,
                      AppSpace.md,
                    ),
                    child: SurfaceCard(
                      padding: const EdgeInsets.all(AppSpace.lg),
                      onTap: visit.rated ? null : () => _rate(visit),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  visit.gymName,
                                  style: AppText.h2(t, size: 16),
                                ),
                              ),
                              if (visit.rated)
                                _stars(t, visit.rating!)
                              else
                                AppButton(
                                  label: 'قيّم',
                                  tone: AppButtonTone.outline,
                                  expand: false,
                                  height: 34,
                                  arrow: false,
                                  onPressed: () => _rate(visit),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: <Widget>[
                              GymIcon(GymIcons.clock,
                                  size: 13, color: t.textFaint),
                              const SizedBox(width: 5),
                              Text(_date(visit.startedAt),
                                  style: AppText.caption(t, size: 13)),
                              const SizedBox(width: AppSpace.md),
                              GymIcon(GymIcons.dumbbell,
                                  size: 13, color: t.textFaint),
                              const SizedBox(width: 5),
                              Text('${visit.minutes} دقيقة',
                                  style: AppText.caption(t, size: 13)),
                            ],
                          ),
                          if (visit.note.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 8),
                            Text(visit.note,
                                style: AppText.body(t, size: 12.5)),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.xxl),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _stars(AppTokens t, int rating) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List<Widget>.generate(
        5,
        (int i) => Padding(
          padding: const EdgeInsets.only(left: 2),
          child: GymIcon(
            GymIcons.star,
            size: 14,
            color: i < rating ? t.accent : t.borderStrong,
            filled: i < rating,
          ),
        ),
      ),
    );
  }
}
