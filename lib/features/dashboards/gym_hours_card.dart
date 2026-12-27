import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/branch_hours.dart';
import '../../models/gym.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_field.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

/// Each branch's opening hours, men's and women's separately.
///
/// The gym types hours as numbers from 0 to 24, which is the only input that
/// cannot be misread: a women's window is optional, and half a window is
/// refused rather than completed with a guess.
class GymHoursCard extends StatefulWidget {
  const GymHoursCard({
    super.key,
    required this.api,
    required this.gymId,
    required this.enabled,
  });

  final ApiClient api;
  final String gymId;
  final bool enabled;

  @override
  State<GymHoursCard> createState() => _GymHoursCardState();
}

class _GymHoursCardState extends State<GymHoursCard> {
  List<GymBranch> _branches = const <GymBranch>[];
  Map<String, BranchHours> _hours = <String, BranchHours>{};
  final Map<String, List<TextEditingController>> _fields =
      <String, List<TextEditingController>>{};
  final Set<String> _busyBranch = <String>{};
  final Map<String, String> _messages = <String, String>{};
  final Map<String, String> _errors = <String, String>{};
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final List<TextEditingController> row in _fields.values) {
      for (final TextEditingController c in row) {
        c.dispose();
      }
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final GymProfile profile = await widget.api.gymProfile(widget.gymId);
      final List<BranchHours> stored =
          await widget.api.branchHours(widget.gymId);
      if (!mounted) {
        return;
      }
      setState(() {
        _branches = profile.branches;
        _hours = <String, BranchHours>{
          for (final BranchHours h in stored) h.branchId: h,
        };
        for (final GymBranch b in _branches) {
          final BranchHours? h = _hours[b.id];
          _fields[b.id] = <TextEditingController>[
            TextEditingController(text: h == null ? '' : '${h.menOpen ~/ 60}'),
            TextEditingController(text: h == null ? '' : '${h.menClose ~/ 60}'),
            TextEditingController(
                text: h?.womenOpen == null ? '' : '${h!.womenOpen! ~/ 60}'),
            TextEditingController(
                text: h?.womenClose == null ? '' : '${h!.womenClose! ~/ 60}'),
          ];
        }
        _ready = true;
      });
    } on Object {
      if (mounted) {
        setState(() => _ready = true);
      }
    }
  }

  Future<void> _save(GymBranch branch) async {
    final List<TextEditingController> f = _fields[branch.id]!;
    final int? menOpen = int.tryParse(f[0].text.trim());
    final int? menClose = int.tryParse(f[1].text.trim());
    if (menOpen == null || menClose == null) {
      setState(() {
        _errors[branch.id] = 'اكتب ساعة فتح وساعة إغلاق للرجال، من 0 لـ 24.';
        _messages.remove(branch.id);
      });
      return;
    }
    final String womenFrom = f[2].text.trim();
    final String womenTo = f[3].text.trim();
    final bool womenGiven = womenFrom.isNotEmpty || womenTo.isNotEmpty;
    int? womenOpen;
    int? womenClose;
    if (womenGiven) {
      womenOpen = int.tryParse(womenFrom);
      womenClose = int.tryParse(womenTo);
      if (womenOpen == null || womenClose == null) {
        setState(() {
          _errors[branch.id] =
              'مواعيد النساء محتاجة الساعتين مع بعض، أو سيبهم فاضيين.';
          _messages.remove(branch.id);
        });
        return;
      }
    }
    setState(() {
      _busyBranch.add(branch.id);
      _errors.remove(branch.id);
      _messages.remove(branch.id);
    });
    try {
      final BranchHours saved = await widget.api.setBranchHours(
        gymId: widget.gymId,
        branchId: branch.id,
        menOpen: menOpen * 60,
        menClose: menClose * 60,
        womenOpen: womenGiven ? womenOpen! * 60 : null,
        womenClose: womenGiven ? womenClose! * 60 : null,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _hours[branch.id] = saved;
        _messages[branch.id] = saved.hasWomen
            ? 'اتسجل: ${saved.menLabel} للرجال، و${saved.womenLabel} للنساء.'
            : 'اتسجل: ${saved.menLabel}. مفيش مواعيد نساء للفرع ده.';
      });
    } on ProfileFailure catch (e) {
      if (mounted) {
        setState(() => _errors[branch.id] = e.message);
      }
    } on Object {
      if (mounted) {
        setState(() => _errors[branch.id] = 'مقدرناش نحفظ مواعيد الفرع.');
      }
    } finally {
      if (mounted) {
        setState(() => _busyBranch.remove(branch.id));
      }
    }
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
              Text('مواعيد العمل', style: AppText.h2(t, size: 16)),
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
                ? 'مواعيد كل فرع، الرجال لوحدهم والنساء لوحدهم. لو الفرع مش بيعمل مواعيد نساء سيب خانتين النساء فاضيين.'
                : 'الإدارة اللي بتفتح خانة مواعيد العمل للجيم. الخانة مقفولة دلوقتي.',
            style: AppText.caption(t, size: 13),
          ),
          if (widget.enabled && _ready)
            for (final GymBranch b in _branches) ...<Widget>[
              const SizedBox(height: AppSpace.md),
              Text(b.name, style: AppText.label(t, size: 13.5)),
              const SizedBox(height: 6),
              Row(
                children: <Widget>[
                  Expanded(
                    child: AppTextField(
                      key: Key('gym-hours-men-open-${b.id}'),
                      controller: _fields[b.id]![0],
                      label: 'فتح رجال',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: AppTextField(
                      key: Key('gym-hours-men-close-${b.id}'),
                      controller: _fields[b.id]![1],
                      label: 'إغلاق رجال',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.sm),
              Row(
                children: <Widget>[
                  Expanded(
                    child: AppTextField(
                      key: Key('gym-hours-women-open-${b.id}'),
                      controller: _fields[b.id]![2],
                      label: 'فتح نساء',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: AppTextField(
                      key: Key('gym-hours-women-close-${b.id}'),
                      controller: _fields[b.id]![3],
                      label: 'إغلاق نساء',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.sm),
              AppButton(
                key: Key('gym-hours-save-${b.id}'),
                label: 'احفظ مواعيد ${b.name}',
                tone: AppButtonTone.outline,
                busy: _busyBranch.contains(b.id),
                onPressed: () => _save(b),
              ),
              if (_errors[b.id] != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.sm),
                  child: Text(_errors[b.id]!,
                      style: AppText.caption(t, size: 13)
                          .copyWith(color: t.accent)),
                ),
              if (_messages[b.id] != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.sm),
                  child: Text(_messages[b.id]!,
                      style: AppText.caption(t, size: 13)),
                ),
            ],
        ],
      ),
    );
  }
}
