import 'package:flutter/material.dart';

/// Design tokens for GymReach.
///
/// One identity, two sets: [NavyTokens] is the dark experience and the primary
/// one, [IvoryTokens] is the light one. Both are built from the same eight
/// colours, and the split between them is only about what sits behind the
/// content:
///
///   Near-black navy #00101E  the page ground, #000D1B at the foot
///   Card navy       #061B2E  cards, #051A2D at the top and #091E33 at the foot
///   Bright emerald  #00D890  actions, badges, the bright end of a gradient
///   Deep emerald    #009060  the far end of a gradient
///   Warm gold       #F8D058  what is genuinely premium, and nothing else
///   Soft white      #F5F8FA  text and icons
///   Cool grey       #A8B6C2  secondary text and icons
///   Navy blue       #102536  inset blocks
///
///
/// These are the labelled values from his own design sheet, not an
/// approximation of them and not a sample of a JPEG that has been through a
/// converter. Where the sheet labels no value, the token is a blend of two that
/// it does label, and says so.
///
/// The effect of the palette is not in any single hex, and it is not a light
/// card either. It is a dark card on a darker page with one bright green on it:
/// about eleven steps between the ground and the card, and then nothing else
/// competing with the emerald. Emerald and gold are the only things in the app
/// allowed to be bright. If a card competes with a button for brightness, the
/// card is too light and the page goes grey.
///
/// Rules that hold on every screen:
///   * emerald is a fill, a border and an icon. It is not body text on navy;
///     the navy carries the text on top of it.
///   * gold is never a large fill and never body text on navy. The sheet is
///     explicit that gold is for what is genuinely exclusive or premium.
///   * the sheet warns against excessive glow and overly bright surfaces, so
///     the glow stays a rumour of light rather than a lamp.
///   * every colour a screen draws comes from here, never from a literal.
abstract class AppTokens {
  const AppTokens();

  /// Stable id used when persisting the choice.
  String get id;

  /// Name of this set, shown in "حسابي".
  String get label;

  /// Label of the switch button: the set it moves you to.
  String get switchLabel;

  Brightness get brightness;

  bool get isDark;

  // ---------------------------------------------------------------------
  // Surfaces, in the order the brief lists them.
  // ---------------------------------------------------------------------

  /// Page background.
  Color get background;

  /// Secondary background: inset fields, quiet blocks.
  Color get surface;

  /// Older name for [surface], kept so screens that ask for an inset block
  /// read the same colour as everything else.
  Color get surfaceAlt => surface;

  /// Cards.
  Color get card;

  /// Elevated surface: sheets, notice strips, floating controls.
  Color get elevated;

  /// Hairline borders and dividers.
  Color get border;

  /// Border of a chosen or focused element.
  Color get borderStrong;

  // ---------------------------------------------------------------------
  // Text.
  // ---------------------------------------------------------------------

  /// Primary text and icons.
  Color get text;

  /// Secondary text: meta lines, hints, captions.
  Color get textMuted;

  /// Tertiary text: units, footnotes, disabled labels.
  Color get textFaint;

  // ---------------------------------------------------------------------
  // Action (emerald).
  // ---------------------------------------------------------------------

  /// The action colour: filled buttons, selected chips, active navigation.
  Color get action;

  /// Text and icons drawn on top of [action]. White, always.
  Color get onAction;

  /// A quiet emerald wash: selected chip ground, tinted rows.
  Color get actionSoft;

  // ---------------------------------------------------------------------
  // Accent (champagne gold).
  // ---------------------------------------------------------------------

  /// Gold as a fill or a border.
  Color get accent;

  /// Gold where it has to read as an icon or a small label on [background].
  /// Darker than [accent] in the light set so it clears contrast.
  Color get accentInk;

  /// Ink drawn on top of [accent] fills.
  Color get onAccent;

  /// The cool accent: turquoise. The far end of the accent gradient, and the
  /// colour of a secondary mark that is not gold.
  Color get accentCool;

  Color get danger;

  /// Positive state: a confirmed booking, a healthy ring.
  Color get success;

  // ---------------------------------------------------------------------
  // Gradients and glass.
  // ---------------------------------------------------------------------

  /// The one primary gradient, #101C2C into #0F6B50 at 135 degrees.
  /// Heroes, premium cards, the selected navigation element, progress areas.
  List<Color> get heroGradient;

  /// Frosted glass laid over [heroGradient].
  List<Color> get glassGradient;

  /// The hairline around a glass surface.
  Color get glassBorder;

  // ---------------------------------------------------------------------
  // Semantic slots the screens already read.
  // ---------------------------------------------------------------------

  /// Gradient behind the paid ad banner and any hero block.
  List<Color> get bannerGradient;

  /// Border colour around the banner.
  Color get bannerBorder;

  /// Tinted block background (selected chip).
  Color get tint;

  /// Tinted block background (notice strips).
  Color get tintAlt;

  /// Text colour inside notice strips.
  Color get stripText;

  /// Text drawn on the banner gradient: paid ads and hero blocks.
  Color get onBanner;

  /// Secondary text drawn on the banner gradient.
  Color get onBannerMuted;
}

/// The primary set: Midnight Navy.
///
/// Navy ground, cards one step up, white text, emerald actions, gold hairlines.
class NavyTokens extends AppTokens {
  const NavyTokens();

  @override
  String get id => 'navy';

  @override
  String get label => 'الوضع الغامق';

  @override
  String get switchLabel => 'الوضع الفاتح';

  @override
  Brightness get brightness => Brightness.dark;

  @override
  bool get isDark => true;

  @override
  Color get background => const Color(0xFF00101E);

  /// An inset block: the ground lifted a hair, so a field reads as a well in
  /// the page rather than a second card.
  @override
  Color get surface => Color.alphaBlend(const Color(0x08FFFFFF), background);

  @override
  Color get card => const Color(0xFF061B2E);

  /// A raised surface: the card lifted a few steps. The sheet labels one card
  /// colour and expresses elevation as a shadow.
  @override
  Color get elevated => Color.alphaBlend(const Color(0x0DFFFFFF), card);

  /// A hairline: the card lifted just enough to read as an edge.
  @override
  Color get border => Color.alphaBlend(const Color(0x0AFFFFFF), card);

  /// A chosen or focused edge: the secondary grey, blended up out of the page.
  @override
  Color get borderStrong => Color.alphaBlend(
        const Color(0xFFA8B6C2).withValues(alpha: 0.35),
        background,
      );

  @override
  Color get text => const Color(0xFFF5F8FA);

  @override
  Color get textMuted => const Color(0xFFA8B6C2);

  /// Tertiary text: the secondary grey, held back rather than invented. 80%,
  /// not 72%: at 72% it clears the page but drops under 4.5:1 on a card.
  @override
  Color get textFaint => const Color(0xFFA8B6C2).withValues(alpha: 0.80);

  @override
  Color get action => const Color(0xFF00D890);

  /// Ink on the bright emerald. White on #00D890 is 1.9:1 and unreadable; the
  /// page's own ground on it is above 9:1. A bright fill carries dark ink.
  @override
  Color get onAction => const Color(0xFF00101E);

  /// A quiet emerald wash: the emerald held at 12% over the ground.
  @override
  Color get actionSoft =>
      Color.alphaBlend(action.withValues(alpha: 0.12), background);

  @override
  Color get accent => const Color(0xFFF8D058);

  @override
  Color get accentInk => const Color(0xFFF8D058);

  @override
  Color get onAccent => const Color(0xFF00101E);

  @override
  Color get accentCool => const Color(0xFF36D6C0);

  /// The sheet carries no error colour. This red is the one value here that is
  /// not from it, kept because a destructive action has to read as destructive
  /// in every product, and stated here rather than hidden.
  @override
  Color get danger => const Color(0xFFE5645B);

  @override
  Color get success => const Color(0xFF00D890);

  @override
  List<Color> get heroGradient => const <Color>[
        Color(0xFF00101E),
        Color(0xFF009060),
      ];

  @override
  List<Color> get glassGradient => <Color>[
        const Color(0xFFF5F8FA).withValues(alpha: 0.10),
        const Color(0xFFF5F8FA).withValues(alpha: 0.04),
      ];

  @override
  Color get glassBorder => const Color(0xFFF5F8FA).withValues(alpha: 0.16);

  @override
  List<Color> get bannerGradient => heroGradient;

  @override
  Color get bannerBorder => const Color(0xFF009060);

  @override
  Color get tint => actionSoft;

  @override
  Color get tintAlt => surface;

  @override
  Color get stripText => const Color(0xFFF8D058);

  @override
  Color get onBanner => const Color(0xFFF5F8FA);

  @override
  Color get onBannerMuted => const Color(0xFFA8B6C2);
}

/// The light set: Warm Ivory.
///
/// Ivory ground, white cards, navy text, the same emerald actions and gold
/// accents. The hero gradient stays navy into emerald, so a hero reads the same
/// in both sets.
class IvoryTokens extends AppTokens {
  const IvoryTokens();

  @override
  String get id => 'ivory';

  @override
  String get label => 'الوضع الفاتح';

  @override
  String get switchLabel => 'الوضع الغامق';

  @override
  Brightness get brightness => Brightness.light;

  @override
  bool get isDark => false;

  @override
  Color get background => const Color(0xFFF5F3EE);

  @override
  Color get surface => const Color(0xFFEAE8E1);

  @override
  Color get card => const Color(0xFFFFFFFF);

  @override
  Color get elevated => const Color(0xFFFFFFFF);

  @override
  Color get border => const Color(0xFFE1DCD0);

  @override
  Color get borderStrong => const Color(0xFFC9C2B0);

  @override
  Color get text => const Color(0xFF101C2C);

  @override
  Color get textMuted => const Color(0xFF5A6B7A);

  @override
  Color get textFaint => const Color(0xFF7A8794);

  @override
  Color get action => const Color(0xFF00805C);

  @override
  Color get onAction => const Color(0xFFF5F8FA);

  @override
  Color get actionSoft => const Color(0xFFE3EDE7);

  @override
  Color get accent => const Color(0xFFF8D058);

  @override
  Color get accentInk => const Color(0xFF8A6A2F);

  @override
  Color get onAccent => const Color(0xFF071522);

  @override
  Color get accentCool => const Color(0xFF36D6C0);

  @override
  Color get danger => const Color(0xFFB3261E);

  @override
  Color get success => const Color(0xFF00805C);

  @override
  List<Color> get heroGradient => const <Color>[
        Color(0xFF00101E),
        Color(0xFF009060),
      ];

  @override
  List<Color> get glassGradient => <Color>[
        const Color(0xFFFFFFFF).withValues(alpha: 0.18),
        const Color(0xFFFFFFFF).withValues(alpha: 0.08),
      ];

  @override
  Color get glassBorder => const Color(0xFFFFFFFF).withValues(alpha: 0.32);

  @override
  List<Color> get bannerGradient => heroGradient;

  @override
  Color get bannerBorder => const Color(0xFFDCD5C5);

  @override
  Color get tint => const Color(0xFFE3EDE7);

  @override
  Color get tintAlt => const Color(0xFFFFFFFF);

  @override
  Color get stripText => const Color(0xFF8A6A2F);

  @override
  Color get onBanner => const Color(0xFFFFFFFF);

  @override
  Color get onBannerMuted => const Color(0xFFD8E2E8);
}
