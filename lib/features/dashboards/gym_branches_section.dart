import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/admin_dashboard.dart';
import '../../models/gym.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';
import 'branch_permissions_screen.dart';

/// The gym's branches as doors: each row says whether the branch is open and
/// whether its permissions were narrowed, and opens that branch's own screen.
class GymBranchesSection extends StatefulWidget {
  const GymBranchesSection({
    super.key,
    required this.api,
    required this.gymId,
    required this.enabled,
    required this.gymGrants,
  });

  final ApiClient api;
  final String gymId;
  final bool enabled;

  /// What the gym itself has, so a branch screen cannot offer more.
  final List<ProviderGrant> gymGrants;

  @override
  State<GymBranchesSection> createState() => _GymBranchesSectionState();
}

class _GymBranchesSectionState extends State<GymBranchesSection> {
  List<GymBranch> _branches = const <GymBranch>[];
  Map<String, Map<String, bool>> _grants = <String, Map<String, bool>>{};
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final GymProfile profile =
          await widget.api.gymProfile(widget.gymId, includeClosed: true);
      final Map<String, Map<String, bool>> grants =
          await widget.api.branchGrants(widget.gymId);
      if (!mounted) {
        return;
      }
      setState(() {
        _branches = profile.branches;
        _grants = grants;
        _ready = true;
      });
    } on Object {
      if (mounted) {
        setState(() => _ready = true);
      }
    }
  }

  bool _narrowed(String branchId) {
    final Map<String, bool>? rows = _grants[branchId];
    if (rows == null) {
      return false;
    }
    return rows.values.any((bool v) => !v);
  }

  Future<void> _open(GymBranch branch) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BranchPermissionsScreen(
          api: widget.api,
          gymId: widget.gymId,
          branch: branch,
          gymGrants: widget.gymGrants,
        ),
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text('الفروع', style: AppText.h2(t, size: 16)),
              const Spacer(),
              Tag(
                label: widget.enabled ? 'مفتوح' : 'مقفول',
                tone: widget.enabled ? TagTone.action : TagTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            widget.enabled
                ? 'افتح فرع وشوف صلاحياته. الفرع يقدر يقلّم من صلاحيات الجيم، وقفله إجراء لوحده.'
                : 'الإدارة اللي بتفتح إدارة الفروع للجيم. الخانة مقفولة دلوقتي.',
            style: AppText.caption(t, size: 13),
          ),
          if (widget.enabled && _ready)
            for (final GymBranch b in _branches)
              InkWell(
                key: Key('gym-branch-${b.id}'),
                onTap: () => _open(b),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(b.name, style: AppText.label(t, size: 13.5)),
                            const SizedBox(height: 2),
                            Text(
                              _narrowed(b.id)
                                  ? 'صلاحيات مقلّمة · ${b.hoursLabel}'
                                  : 'صلاحيات زي الجيم · ${b.hoursLabel}',
                              style: AppText.caption(t, size: 13),
                            ),
                          ],
                        ),
                      ),
                      Tag(
                        label: b.openNow ? 'فاتح' : 'مقفول',
                        tone: b.openNow ? TagTone.action : TagTone.neutral,
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
