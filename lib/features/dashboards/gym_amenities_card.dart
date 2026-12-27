import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/gym.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

/// The gym's amenities, picked from the app's own list and shown on its page.
///
/// The list is a catalogue rather than free text: a member reading the gym's
/// page is reading a claim the gym can only make from a known set.
class GymAmenitiesCard extends StatefulWidget {
  const GymAmenitiesCard({
    super.key,
    required this.api,
    required this.gymId,
    required this.enabled,
  });

  final ApiClient api;
  final String gymId;
  final bool enabled;

  @override
  State<GymAmenitiesCard> createState() => _GymAmenitiesCardState();
}

class _GymAmenitiesCardState extends State<GymAmenitiesCard> {
  List<Amenity> _catalogue = const <Amenity>[];
  final Set<String> _chosen = <String>{};
  bool _ready = false;
  bool _busy = false;
  String? _message;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final List<Amenity> catalogue = await widget.api.amenityCatalogue();
      final List<Amenity> mine = await widget.api.gymAmenities(widget.gymId);
      if (!mounted) {
        return;
      }
      setState(() {
        _catalogue = catalogue;
        _chosen
          ..clear()
          ..addAll(mine.map((Amenity a) => a.id));
        _ready = true;
      });
    } on Object {
      if (mounted) {
        setState(() => _ready = true);
      }
    }
  }

  Future<void> _save() async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      final List<Amenity> saved = await widget.api
          .setGymAmenities(gymId: widget.gymId, amenityIds: _chosen.toList());
      if (!mounted) {
        return;
      }
      setState(() {
        _chosen
          ..clear()
          ..addAll(saved.map((Amenity a) => a.id));
        _message = 'المرافق اتسجلت: ${saved.length} مرفق ظاهر على صفحة الجيم.';
      });
    } on ProfileFailure catch (e) {
      if (mounted) {
        setState(() => _error = e.message);
      }
    } on Object {
      if (mounted) {
        setState(() => _error = 'مقدرناش نحفظ المرافق.');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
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
              Text('المرافق', style: AppText.h2(t, size: 16)),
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
                ? 'اختار اللي الجيم فيه فعلًا. اللي تختاره هو اللي بيظهر للاعب في صفحة الجيم.'
                : 'الإدارة اللي بتفتح خانة المرافق للجيم. الخانة مقفولة دلوقتي.',
            style: AppText.caption(t, size: 13),
          ),
          if (widget.enabled && _ready) ...<Widget>[
            const SizedBox(height: AppSpace.md),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final Amenity a in _catalogue)
                  _AmenityChip(
                    amenity: a,
                    chosen: _chosen.contains(a.id),
                    onTap: _busy
                        ? null
                        : () => setState(() {
                              if (!_chosen.remove(a.id)) {
                                _chosen.add(a.id);
                              }
                            }),
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.md),
            AppButton(
              key: const Key('gym-amenities-save'),
              label: 'احفظ المرافق',
              tone: AppButtonTone.outline,
              busy: _busy,
              onPressed: _save,
            ),
          ],
          if (_error != null) ...<Widget>[
            const SizedBox(height: AppSpace.sm),
            Text(_error!,
                style: AppText.caption(t, size: 13).copyWith(color: t.accent)),
          ],
          if (_message != null) ...<Widget>[
            const SizedBox(height: AppSpace.sm),
            Text(_message!, style: AppText.caption(t, size: 13)),
          ],
        ],
      ),
    );
  }
}

class _AmenityChip extends StatelessWidget {
  const _AmenityChip({
    required this.amenity,
    required this.chosen,
    required this.onTap,
  });

  final Amenity amenity;
  final bool chosen;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return InkWell(
      key: Key('gym-amenity-${amenity.id}'),
      borderRadius: AppRadius.pillAll,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: chosen ? t.tint : Colors.transparent,
          borderRadius: AppRadius.pillAll,
          border: Border.all(color: chosen ? t.action : t.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (chosen) ...<Widget>[
              GymIcon(GymIcons.check,
                  size: 13, color: t.action, strokeWidth: 2.6),
              const SizedBox(width: 6),
            ],
            Text(
              amenity.label,
              style: TextStyle(
                color: chosen ? t.action : t.textMuted,
                fontSize: 12.5,
                fontWeight: chosen ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
