import 'package:flutter/material.dart';

import '../../../models/gym.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/tokens.dart';

/// Icons for the amenity ids the data layer returns. Unknown ids fall back to a
/// neutral mark, so a new amenity from the backend never breaks the screen.
IconData amenityIcon(String id) {
  switch (id) {
    case 'weights':
      return Icons.fitness_center;
    case 'cardio':
      return Icons.directions_run;
    case 'classes':
      return Icons.groups_outlined;
    case 'trainer':
      return Icons.sports_outlined;
    case 'locker':
      return Icons.lock_outline;
    case 'shower':
      return Icons.shower_outlined;
    case 'wifi':
      return Icons.wifi;
    case 'parking':
      return Icons.local_parking;
    case 'sauna':
      return Icons.hot_tub_outlined;
    case 'pool':
      return Icons.pool;
    case 'cafe':
      return Icons.local_cafe_outlined;
    case 'crossfit':
      return Icons.sports_martial_arts;
    case 'women':
      return Icons.female;
    case 'zumba':
      return Icons.music_note_outlined;
    case 'open24':
      return Icons.schedule;
    default:
      return Icons.check;
  }
}

/// The amenities block on the gym profile: a wrapped grid of small tiles.
class AmenityGrid extends StatelessWidget {
  const AmenityGrid({super.key, required this.amenities});

  final List<Amenity> amenities;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: <Widget>[
          for (final Amenity amenity in amenities)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: AppRadius.pillAll,
                border: Border.all(color: t.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(amenityIcon(amenity.id), size: 15, color: t.action),
                  const SizedBox(width: 7),
                  Text(
                    amenity.label,
                    style: TextStyle(
                      color: t.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
