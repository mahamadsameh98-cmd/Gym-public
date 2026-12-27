import 'package:flutter/material.dart';

import '../data/demo_flags.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'tag.dart';

/// Says on the face of the screen that its numbers are sample data.
///
/// The nutrition path runs on the demo client, so every member, sheet and
/// measurement on it is invented. A professional looking at the screen asks
/// where the data comes from before he asks anything else, and the answer
/// belongs on the screen rather than in a conversation afterwards. It goes away
/// on its own when [demoData] goes false.
class DemoNote extends StatelessWidget {
  const DemoNote({super.key, this.what});

  /// What exactly is invented here, when the screen's own words say it better.
  final String? what;

  @override
  Widget build(BuildContext context) {
    if (!demoData) {
      return const SizedBox.shrink();
    }
    final AppTokens t = TokensScope.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        AppSpace.sm,
        AppSpace.lg,
        AppSpace.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Tag(label: 'بيانات تجريبية', tone: TagTone.accent),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Text(
              what ?? 'الأرقام دي عيّنة من الإعداد، مش سجل حد حقيقي.',
              style: AppText.meta(t, size: 13),
            ),
          ),
        ],
      ),
    );
  }
}
