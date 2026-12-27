// The palette, measured rather than described.
//
// His design sheet labels eight colours, and those eight are the palette. What
// this file guards is not the hexes for their own sake but the three things
// that make his screens look alive and ours looked dead:
//
//   1. the card sits visibly above the ground it is drawn on;
//   2. the ground stays navy down the whole page;
//   3. the emerald stays at the head, on the cards and in the actions.
//
// Plus the two that break silently: text chosen for a lighter navy going weak,
// and a label on a bright fill that nobody can read.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/theme/surfaces.dart';
import 'package:gym_reach/theme/tokens.dart';

/// WCAG relative luminance, 0..1.
double _relativeLuminance(Color c) {
  double channel(double v) =>
      v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

/// Contrast ratio between two colours, 1..21.
double _contrast(Color a, Color b) {
  final double la = _relativeLuminance(a);
  final double lb = _relativeLuminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// The plain mean of the three channels, 0..255. Not perceptual, but it is the
/// number a screenshot can be sampled with, so it is the one that can be put
/// beside a mockup.
double _meanStep(Color c) => (c.r * 255 + c.g * 255 + c.b * 255) / 3;

/// A colour flattened onto an opaque background, the way it renders.
Color _flat(Color c, Color on) => Color.alphaBlend(c, on);

String _hex(Color c) =>
    '#${(c.r * 255).round().toRadixString(16).padLeft(2, '0')}'
            '${(c.g * 255).round().toRadixString(16).padLeft(2, '0')}'
            '${(c.b * 255).round().toRadixString(16).padLeft(2, '0')}'
        .toUpperCase();

void main() {
  const AppTokens t = NavyTokens();

  group('the eight labelled colours are the palette', () {
    test('ground, navy blue, card', () {
      expect(_hex(t.background), '#00101E');
      expect(_hex(AppSurfaces.deepNavy), '#000D1B');
      expect(_hex(t.card), '#061B2E');
    });

    test('emerald, deep emerald, turquoise', () {
      expect(_hex(t.action), '#00D890');
      expect(_hex(t.heroGradient.last), '#009060');
      expect(_hex(t.accentCool), '#36D6C0');
    });

    test('gold, white, gray', () {
      expect(_hex(t.accent), '#F8D058');
      expect(_hex(t.text), '#F5F8FA');
      expect(_hex(t.textMuted), '#A8B6C2');
    });

    test('the one colour the sheet does not label', () {
      // The error red. If a second invented colour appears, it has to be
      // argued for the same way this one is.
      expect(_hex(t.danger), '#E5645B');
    });
  });

  group('1. the card sits above the ground, and only just', () {
    test('between eight and eighteen steps, at both ends of the card', () {
      final LinearGradient card = AppSurfaces.cardGradient(t);
      final LinearGradient page = AppSurfaces.pageGradient(t);

      final double top =
          _meanStep(card.colors.first) - _meanStep(page.colors.first);
      final double foot =
          _meanStep(card.colors.last) - _meanStep(page.colors.last);

      expect(top, greaterThanOrEqualTo(8),
          reason: 'a card that matches the page is invisible');
      expect(foot, greaterThanOrEqualTo(8));
      // And the other side of it: a card pushed up until it is obvious turns
      // the page into grey cards on a navy ground, which is the failure that
      // made his screen look dead in the first place.
      expect(top, lessThanOrEqualTo(18));
      expect(foot, lessThanOrEqualTo(18));
    });

    test('the card never competes with the emerald for brightness', () {
      final LinearGradient card = AppSurfaces.cardGradient(t);
      for (final Color c in card.colors) {
        expect(_meanStep(t.action) - _meanStep(c), greaterThan(40),
            reason: 'emerald is the bright thing; a card is a dark surface');
      }
    });
  });

  group('2. the ground stays navy', () {
    test('there is no emerald in the page at all', () {
      final LinearGradient page = AppSurfaces.pageGradient(t);
      // The emerald belongs to the actions and the marks. A green page makes
      // every surface on it read as grey.
      expect(page.colors[0], t.background);
      expect(page.colors[1], t.background);
      expect(page.stops![1], lessThanOrEqualTo(0.2));
    });

    test('the foot of the page drifts darker, it does not change colour', () {
      final LinearGradient page = AppSurfaces.pageGradient(t);
      expect(page.colors.last, AppSurfaces.deepNavy);
      // A drift, not a second ground: a few steps darker at the foot.
      final double drift =
          _meanStep(t.background) - _meanStep(AppSurfaces.deepNavy);
      expect(drift, greaterThan(0));
      expect(drift, lessThan(5));
    });
  });

  group('3. text holds up on the ground and on a card', () {
    test('primary, secondary and tertiary on the page', () {
      expect(_contrast(t.text, t.background), greaterThan(7));
      expect(_contrast(_flat(t.textMuted, t.background), t.background),
          greaterThanOrEqualTo(4.5));
      expect(_contrast(_flat(t.textFaint, t.background), t.background),
          greaterThanOrEqualTo(4.5));
    });

    test('the same three on a card', () {
      expect(_contrast(t.text, t.card), greaterThan(7));
      expect(_contrast(_flat(t.textMuted, t.card), t.card),
          greaterThanOrEqualTo(4.5));
      expect(_contrast(_flat(t.textFaint, t.card), t.card),
          greaterThanOrEqualTo(4.5));
    });

    test('gold and the error red on the page', () {
      expect(_contrast(t.accent, t.background), greaterThanOrEqualTo(4.5));
      expect(_contrast(t.danger, t.background), greaterThanOrEqualTo(4.5));
    });
  });

  group('ink is chosen for the fill it sits on', () {
    test('the bright emerald carries dark ink, not white', () {
      // White on #00C98B is 2.2:1: the button looks right and its label is
      // unreadable. That is the trap of a bright emerald.
      expect(_contrast(t.onAction, t.action), greaterThanOrEqualTo(4.5));
      expect(_contrast(Colors.white, t.action), lessThan(3));
    });

    test('gold carries dark ink', () {
      expect(_contrast(t.onAccent, t.accent), greaterThanOrEqualTo(4.5));
    });

    test('the far end of the button gradient still carries its label', () {
      final LinearGradient button = AppSurfaces.buttonGradient(t);
      expect(
          _contrast(t.onAction, button.colors.last), greaterThanOrEqualTo(4.5));
    });
  });
}
