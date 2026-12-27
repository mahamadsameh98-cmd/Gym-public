import 'package:flutter/material.dart';

import 'tokens.dart';

/// The visual devices that make a surface look made rather than filled.
///
/// Defined once, here, so every screen uses the same gradient, the same
/// hairline, the same glow. Five screens built by hand in five slightly
/// different ways is how an app starts to look assembled instead of designed.
abstract final class AppSurfaces {
  /// A card's own light: a little lighter at the top than at the bottom, so the
  /// surface reads as a plane catching light rather than a flat rectangle.
  static LinearGradient cardGradient(AppTokens t) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        // Measured, not eyeballed: the card has to sit clearly above the page
        // behind it. A delta you have to be told about is not a delta.
        //
        // The light on top is 7%, and the card is his #142B3D. The sheet
        // warns against overly bright surfaces: a card lifted much further
        // stops being his card and becomes a slate panel. Most of the
        // separation comes from the ground being #071522, which is twelve
        // steps below the card before any light is added.
        // His own card, sampled: #051A2D at its top, #091E33 at its foot. No
        // light is added. The card is eleven steps above the ground and that
        // is the whole separation; a card lifted further turns the page grey
        // and competes with the emerald, which is the only bright thing here.
        colors: const <Color>[
          Color(0xFF051A2D),
          Color(0xFF091E33),
        ],
      );

  /// The one-pixel lighter edge along the top of a card. Subtle on purpose: it
  /// is the thing the eye reads as thickness.
  static Border topEdge(AppTokens t) => Border(
        top: BorderSide(
          color: Colors.white.withValues(alpha: t.isDark ? 0.18 : 0.6),
        ),
      );

  /// The light under a primary button: one soft emerald pool beneath the pill,
  /// never on it.
  static List<BoxShadow> buttonGlow(AppTokens t) => <BoxShadow>[
        BoxShadow(
          color: t.action.withValues(alpha: t.isDark ? 0.26 : 0.16),
          blurRadius: 26,
          spreadRadius: -4,
          offset: const Offset(0, 8),
        ),
      ];

  /// A soft emerald halo behind a primary surface. Low opacity, large blur,
  /// drawn behind and never on top, and never on more than one surface at a
  /// time or the page turns into a lamp.
  static List<BoxShadow> glow(AppTokens t) => <BoxShadow>[
        BoxShadow(
          // The sheet asks for no excessive glow: this is a rumour of light
          // under a surface, not a lamp.
          color: t.action.withValues(alpha: t.isDark ? 0.14 : 0.10),
          blurRadius: 42,
          spreadRadius: -6,
          offset: const Offset(0, 10),
        ),
      ];

  /// Fades a photograph into the card it sits in, instead of framing it in a
  /// box: the image ends where the card begins.
  static const ShaderMask imageFade = ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: _fadeDown,
  );

  static Shader _fadeDown(Rect bounds) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[Color(0xFFFFFFFF), Color(0x00FFFFFF)],
        stops: <double>[0.35, 1.0],
      ).createShader(bounds);

  /// The page's own background: a gradient rather than a flat fill, deepest at
  /// the bottom so the top of the page carries the weight.
  /// The page is a navy product with emerald light in it, not a green product.
  /// The emerald lives in the top fifth, behind the header and the cover, and
  /// is gone before the first card; from there the ground settles on deep navy
  /// and stays there. A wash down the whole page reads as a green app.
  static LinearGradient pageGradient(AppTokens t) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          // No emerald in the page itself: the emerald belongs to the actions
          // and the marks, and a green page makes everything on it look dull.
          t.background,
          t.background,
          deepNavy,
        ],
        stops: const <double>[0.0, 0.16, 1.0],
      );

  /// The light at the head of a page, without a picture in it.
  ///
  /// An empty cover is not a hero: a hero gradient is navy into deep emerald,
  /// and a band of it with nothing on it reads as a green banner bolted to the
  /// top of the page. An empty cover is the ground with the emerald light in
  /// it, which is what the top of the page already is.
  static LinearGradient headLight(AppTokens t) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          Color.alphaBlend(t.action.withValues(alpha: 0.10), t.background),
          t.background,
        ],
      );

  /// The foot of the page: the darkest value sampled off his own screen. The
  /// ground above it is #00101E, so the page drifts from one to the other and
  /// stays navy the whole way down.
  static const Color deepNavy = Color(0xFF000D1B);

  /// A primary button's fill: the sheet's primary gradient direction, emerald
  /// into a deeper emerald. The far end is a blend of his emerald with a
  /// little black rather than his #087A60, because the label on a button is
  /// the page's deep navy and #087A60 only carries it at 3.4:1. The deep
  /// emerald is kept for gradients that carry no small text.
  static LinearGradient buttonGradient(AppTokens t) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        // Emerald into deep emerald, stopping where the label still reads.
        // All the way to #009060 the navy ink drops to 3.4:1; at #009E70 it is
        // 5:1. A gradient that passes at one end and fails at the other is the
        // classic version of this mistake, so the far end is measured, not
        // picked.
        colors: <Color>[
          t.action,
          const Color(0xFF009E70),
        ],
      );
}
