import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/gym_rating.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

/// The reviews members left, and the gym's answer to each.
///
/// The answer is written here and read on the gym's own page under the review
/// it answers. One answer per review, and it can be taken back: a gym that
/// replied while it was angry should be able to remove its own words, not have
/// to live with them on its page.
class GymReviewsScreen extends StatefulWidget {
  const GymReviewsScreen({
    super.key,
    required this.api,
    required this.gymId,
  });

  final ApiClient api;
  final String gymId;

  @override
  State<GymReviewsScreen> createState() => _GymReviewsScreenState();
}

class _GymReviewsScreenState extends State<GymReviewsScreen> {
  late Future<List<GymRating>> _rows = widget.api.gymRatings(widget.gymId);
  String _message = '';

  void _reload() {
    setState(() => _rows = widget.api.gymRatings(widget.gymId));
  }

  Future<void> _answer(GymRating rating, String reply) async {
    try {
      await widget.api.replyToGymRating(ratingId: rating.id, reply: reply);
      if (!mounted) {
        return;
      }
      setState(() => _message =
          reply.trim().isEmpty ? 'الرد اتشال.' : 'الرد ظهر على صفحة الجيم.');
      _reload();
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'مقدرناش نحفظ الرد. جرّب تاني.');
      }
    }
  }

  Future<void> _write(GymRating rating) async {
    final TextEditingController controller =
        TextEditingController(text: rating.ownerReply);
    final String? reply = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        final AppTokens t = TokensScope.of(dialogContext);
        return AlertDialog(
          backgroundColor: t.elevated,
          title: Text('رد الجيم', style: AppText.h2(t, size: 18)),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLines: 4,
            minLines: 3,
            style: AppText.body(t, size: 14),
            decoration: const InputDecoration(
              hintText: 'اكتب ردك على التقييم',
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('إلغاء'),
            ),
            TextButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(controller.text.trim()),
              child: const Text('انشر'),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (reply == null || !mounted) {
      return;
    }
    await _answer(rating, reply);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            ScreenHeader(title: 'تقييمات الأعضاء'),
            Expanded(
              child: FutureBuilder<List<GymRating>>(
                future: _rows,
                builder: (BuildContext context,
                    AsyncSnapshot<List<GymRating>> snap) {
                  final List<GymRating>? rows = snap.data;
                  if (rows == null) {
                    return Center(
                      child: CircularProgressIndicator(color: t.action),
                    );
                  }
                  if (rows.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(AppSpace.lg),
                      child: Text(
                        'لسه مفيش عضو قيّم الجيم.',
                        style: AppText.body(t, size: 14),
                      ),
                    );
                  }
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      AppSpace.sm,
                      AppSpace.lg,
                      AppSpace.xxl,
                    ),
                    children: <Widget>[
                      if (_message.isNotEmpty) ...<Widget>[
                        Text(_message, style: AppText.caption(t, size: 12)),
                        const SizedBox(height: AppSpace.md),
                      ],
                      for (final GymRating r in rows) ...<Widget>[
                        _ReviewCard(
                          rating: r,
                          onAnswer: () => _write(r),
                          onRemove:
                              r.replied ? () => _answer(r, '') : null,
                        ),
                        const SizedBox(height: AppSpace.md),
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.rating,
    required this.onAnswer,
    this.onRemove,
  });

  final GymRating rating;
  final VoidCallback onAnswer;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(rating.memberName,
                    style: AppText.label(t, size: 14)),
              ),
              Text(fullDate(rating.createdAt),
                  style: AppText.meta(t, size: 12)),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              for (int i = 0; i < 5; i++)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 3),
                  child: GymIcon(
                    GymIcons.star,
                    size: 13,
                    color: i < rating.stars ? t.accent : t.borderStrong,
                    filled: i < rating.stars,
                  ),
                ),
            ],
          ),
          if (rating.note.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpace.sm),
            Text(rating.note, style: AppText.body(t, size: 13)),
          ],
          const SizedBox(height: AppSpace.md),
          if (rating.replied) ...<Widget>[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpace.md),
              decoration: BoxDecoration(
                color: t.surfaceAlt,
                borderRadius: AppRadius.sm == 0
                    ? BorderRadius.zero
                    : BorderRadius.circular(AppRadius.sm),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('رد الجيم', style: AppText.meta(t, size: 11)),
                  const SizedBox(height: 4),
                  Text(rating.ownerReply, style: AppText.body(t, size: 13)),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            Row(
              children: <Widget>[
                TextButton(
                  onPressed: onAnswer,
                  child: Text('عدّل الرد',
                      style: AppText.body(t, size: 13)
                          .copyWith(color: t.action)),
                ),
                TextButton(
                  onPressed: onRemove,
                  child: Text('امسح الرد',
                      style: AppText.body(t, size: 13)
                          .copyWith(color: t.danger)),
                ),
              ],
            ),
          ] else
            AppButton(
              label: 'رد على التقييم',
              tone: AppButtonTone.outline,
              arrow: false,
              height: 40,
              onPressed: onAnswer,
            ),
        ],
      ),
    );
  }
}
