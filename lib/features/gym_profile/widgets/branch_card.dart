import 'package:flutter/material.dart';
import '../../../models/gym.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/gym_icons.dart';
import '../../../theme/tokens.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/surface_card.dart';
import '../../../widgets/tag.dart';

/// One branch on the gym profile: where it is, when it opens, how full it is,
/// and the way into the booking flow.
class BranchCard extends StatelessWidget {
  const BranchCard({
    super.key,
    required this.branch,
    required this.onBook,
    this.onMap,
    this.onCall,
    this.selected = false,
  });

  final GymBranch branch;
  final VoidCallback onBook;

  /// Show this branch on the app's own map. Null for a branch with no verified
  /// pin, because there is nothing to point at.
  final VoidCallback? onMap;

  /// Call the branch. Null when the branch has no number: a phone icon that
  /// dials nothing is worse than no phone icon.
  final VoidCallback? onCall;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return SurfaceCard(
      margin: const EdgeInsets.only(bottom: 12),
      highlighted: selected,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  branch.name,
                  style: TextStyle(
                    color: t.text,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Tag(
                label: branch.openNow ? 'فاتح دلوقتي' : 'مقفول',
                tone: branch.openNow ? TagTone.action : TagTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(branch.address, style: AppText.meta(t)),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              GymIcon(GymIcons.clock, size: 14, color: t.textMuted),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  branch.hoursLabel,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.meta(t, size: 13),
                ),
              ),
              const SizedBox(width: 12),
              GymIcon(GymIcons.navigate, size: 14, color: t.textMuted),
              const SizedBox(width: 5),
              Text(branch.distanceLabel, style: AppText.meta(t, size: 13)),
            ],
          ),
          // The women's window gets its own line: at 360dp the two windows on
          // one line do not fit, and a hidden window is worse than a second
          // line.
          if (branch.womenHours.isNotEmpty) ...<Widget>[
            const SizedBox(height: 4),
            Row(
              children: <Widget>[
                GymIcon(GymIcons.clock, size: 14, color: t.textMuted),
                const SizedBox(width: 5),
                Flexible(
                  child: Text('نساء ${branch.womenHours}',
                      overflow: TextOverflow.ellipsis,
                      style: AppText.meta(t, size: 13)),
                ),
              ],
            ),
          ],
          // The way to the branch is the app's own map, which is drawn from
          // OpenStreetMap tiles and needs no key, no billing and no Google. It
          // used to hand the coordinates to Google Maps in another app; that
          // cost the member his own map and sent his search to a company this
          // build does not use for anything.
          // The branch's own number, where a member with a question would
          // look for it. Shown as the number itself rather than a button
          // called "call": he may want to read it, write it down or dial it
          // from another phone.
          if (onCall != null && branch.phone.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            InkWell(
              key: Key('branch-call-${branch.id}'),
              borderRadius: AppRadius.pillAll,
              onTap: onCall,
              child: Row(
                children: <Widget>[
                  Icon(Icons.call_outlined, size: 15, color: t.action),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      branch.phone,
                      overflow: TextOverflow.ellipsis,
                      textDirection: TextDirection.ltr,
                      style:
                          AppText.label(t, size: 13).copyWith(color: t.action),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (onMap != null) ...<Widget>[
            const SizedBox(height: 10),
            InkWell(
              key: Key('branch-map-${branch.id}'),
              borderRadius: AppRadius.pillAll,
              onTap: onMap,
              child: Row(
                children: <Widget>[
                  GymIcon(GymIcons.navigate, size: 15, color: t.action),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'افتح الموقع على الخريطة',
                      overflow: TextOverflow.ellipsis,
                      style:
                          AppText.label(t, size: 13).copyWith(color: t.action),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (!selected) ...<Widget>[
            const SizedBox(height: 12),
            AppButton(
              label: 'اشترك من الفرع ده',
              tone: AppButtonTone.outline,
              onPressed: onBook,
            ),
          ],
        ],
      ),
    );
  }
}
