import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'motion.dart';
import 'tokens.dart';

/// Makes the active token set reachable from any widget.
class TokensScope extends InheritedWidget {
  const TokensScope({
    super.key,
    required this.tokens,
    required super.child,
  });

  final AppTokens tokens;

  static AppTokens of(BuildContext context) {
    final TokensScope? scope =
        context.dependOnInheritedWidgetOfExactType<TokensScope>();
    assert(scope != null, 'TokensScope is missing above this widget');
    return scope!.tokens;
  }

  @override
  bool updateShouldNotify(TokensScope oldWidget) => oldWidget.tokens != tokens;
}

/// Corner radii, and what each one is for.
///
/// The scale is a rule, not a menu: a chip, a tag or any single-line control
/// is a [pill]; a card, a sheet, a dialog and an image take [card]; a button
/// takes [button], which is the same pill. Multi-line inputs use [card].
/// [sm], [md] and [lg] are the
/// leftovers: an inner panel, a bubble, a corner. Nothing is square except a
/// hairline or a divider.
class AppRadius {
  const AppRadius._();

  static const double xs = 10;
  static const double sm = 14;
  static const double button = 999;
  static const double md = 18;
  static const double card = 20;
  static const double lg = 24;
  static const double pill = 999;

  static BorderRadius get buttonAll => BorderRadius.circular(button);
  static BorderRadius get cardAll => BorderRadius.circular(card);
  static BorderRadius get smAll => BorderRadius.circular(sm);
  static BorderRadius get mdAll => BorderRadius.circular(md);
  static BorderRadius get pillAll => BorderRadius.circular(pill);
}

/// Spacing steps. Every gap in the app is one of these.
class AppSpace {
  const AppSpace._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 28;
}

/// Motion. Subtle and short: press feedback, ring sweeps, card fades.
class AppMotion {
  const AppMotion._();

  static const Duration fast = Duration(milliseconds: 140);
  static const Duration base = Duration(milliseconds: 260);
  static const Duration slow = Duration(milliseconds: 620);
  static const Curve curve = Curves.easeOutCubic;
}

/// Gradients built from the token sets.
class AppGradients {
  const AppGradients._();

  /// The one primary gradient: #101C2C into #0F6B50 at 135 degrees.
  static LinearGradient hero(AppTokens t) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: t.heroGradient,
      );

  /// The same gradient the other way up, for the small selected-tab pill where
  /// the emerald has to be visible at 30px.
  static LinearGradient navPill(AppTokens t) => LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: t.heroGradient.reversed.toList(),
      );

  /// The sheet's primary gradient: emerald into deep emerald, at the 120
  /// degrees it names. For badges, progress fills and small surfaces that carry
  /// no text; a button uses [AppSurfaces.buttonGradient], which keeps its far
  /// end light enough for the label.
  static LinearGradient primary(AppTokens t) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[t.action, t.heroGradient.last],
      );

  /// The sheet's accent gradient: turquoise through emerald into deep emerald.
  static LinearGradient accent(AppTokens t) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[t.accentCool, t.action, t.heroGradient.last],
        stops: const <double>[0.0, 0.55, 1.0],
      );

  /// Frosted glass over a hero.
  static LinearGradient glass(AppTokens t) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: t.glassGradient,
      );
}

/// Builds a Material theme out of a token set.
ThemeData buildAppTheme(AppTokens tokens) {
  final ColorScheme scheme = ColorScheme(
    brightness: tokens.brightness,
    primary: tokens.action,
    onPrimary: tokens.onAction,
    secondary: tokens.accent,
    onSecondary: tokens.onAccent,
    error: tokens.danger,
    onError: Colors.white,
    surface: tokens.card,
    onSurface: tokens.text,
  );

  final TextTheme text = TextTheme(
    displayLarge: AppText.h1(tokens, size: 36),
    displayMedium: AppText.h1(tokens, size: 32),
    headlineLarge: AppText.h1(tokens),
    headlineMedium: AppText.h2(tokens),
    headlineSmall: AppText.h2(tokens, size: 20),
    titleLarge: AppText.h2(tokens, size: 20),
    titleMedium: AppText.label(tokens),
    titleSmall: AppText.label(tokens, size: 14),
    bodyLarge: AppText.body(tokens, size: 16),
    bodyMedium: AppText.body(tokens),
    bodySmall: AppText.meta(tokens),
    labelLarge: AppText.button(tokens),
    labelMedium: AppText.caption(tokens),
    labelSmall: AppText.caption(tokens, size: 12),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: tokens.brightness,
    fontFamily: AppText.latinFamily,
    fontFamilyFallback: AppText.fallback,
    colorScheme: scheme,
    textTheme: text,
    scaffoldBackgroundColor: tokens.background,
    canvasColor: tokens.background,
    dividerColor: tokens.border,
    splashFactory: InkSparkle.splashFactory,
    // One transition for every screen in the app, in both directions.
    pageTransitionsTheme: AppMotionOf.pageTransitions(),
    iconTheme: IconThemeData(color: tokens.textMuted, size: 22),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: tokens.action,
      selectionColor: tokens.action.withValues(alpha: 0.25),
      selectionHandleColor: tokens.action,
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: InputBorder.none,
      hintStyle: AppText.body(tokens, size: 15).copyWith(
        color: tokens.textFaint,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: tokens.elevated,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.card),
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: tokens.elevated,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.cardAll),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: tokens.elevated,
      contentTextStyle: AppText.body(tokens, size: 14).copyWith(
        color: tokens.text,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: AppRadius.smAll),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: tokens.action,
      linearTrackColor: tokens.surface,
      circularTrackColor: tokens.surface,
    ),
  );
}

/// The type scale: Montserrat, five roles.
///
///   H1      Bold      32-36
///   H2      SemiBold  20-24
///   Body    Regular   14-16
///   Caption Medium    12
///   Button  SemiBold  14-16
class AppText {
  /// The app's face. Montserrat carries no Arabic glyphs, so every style names
  /// the fallbacks too: without them the Arabic text is measured against a font
  /// the app never chose, and a fixed line height then crops the tallest
  /// letters. The theme declared this fallback from the start; the styles the
  /// screens actually use did not.
  static const String latinFamily = 'Montserrat';
  /// What draws the letters Montserrat cannot.
  ///
  /// Roboto was first in this list and cannot draw Arabic at all: every Arabic
  /// character fell through it to whatever the device happened to have, which
  /// is why the same sentence wore a different face on every phone. Noto Sans
  /// Arabic ships with the app now, so this is a choice rather than a hope.
  static const List<String> fallback = <String>['Noto Sans Arabic'];

  const AppText._();

  /// H1: screen titles and hero headlines. Bold, 32-36.
  static TextStyle h1(AppTokens t, {double size = 34}) => TextStyle(
        color: t.text,
        fontFamily: latinFamily,
        fontFamilyFallback: fallback,
        fontSize: size,
        fontWeight: FontWeight.w700,
        height: 1.22,
        letterSpacing: -0.6,
      );

  /// H2: section titles and card headlines. SemiBold, 20-24.
  static TextStyle h2(AppTokens t, {double size = 22}) => TextStyle(
        color: t.text,
        fontFamily: latinFamily,
        fontFamilyFallback: fallback,
        fontSize: size,
        fontWeight: FontWeight.w600,
        height: 1.3,
        letterSpacing: -0.3,
      );

  /// Body: running text and values. Regular, 14-16.
  static TextStyle body(AppTokens t, {double size = 15}) => TextStyle(
        color: t.text,
        fontFamily: latinFamily,
        fontFamilyFallback: fallback,
        fontSize: size,
        fontWeight: FontWeight.w400,
        height: 1.55,
      );

  /// Caption: meta lines, units, footnotes. Medium, 12.
  static TextStyle caption(AppTokens t, {double size = 12}) => TextStyle(
        color: t.textMuted,
        fontFamily: latinFamily,
        fontFamilyFallback: fallback,
        fontSize: size,
        fontWeight: FontWeight.w500,
        height: 1.4,
      );

  /// Button label. SemiBold, 14-16.
  static TextStyle button(AppTokens t, {double size = 15}) => TextStyle(
        color: t.text,
        fontFamily: latinFamily,
        fontFamilyFallback: fallback,
        fontSize: size,
        fontWeight: FontWeight.w600,
        height: 1.2,
        letterSpacing: 0.1,
      );

  /// Overline: the small tracked label above a hero title.
  static TextStyle overline(AppTokens t, {double size = 11}) => TextStyle(
        color: t.accentInk,
        fontFamily: latinFamily,
        fontFamilyFallback: fallback,
        fontSize: size,
        fontWeight: FontWeight.w600,
        height: 1.2,
        letterSpacing: 1.8,
      );

  // Old names, kept so every screen reads one place. They now map onto the
  // scale above rather than the prototype's pixel sizes.
  static TextStyle display(AppTokens t, {double size = 34}) =>
      h1(t, size: size);

  static TextStyle title(AppTokens t, {double size = 22}) => h2(t, size: size);

  static TextStyle label(AppTokens t, {double size = 15}) => TextStyle(
        color: t.text,
        fontFamily: latinFamily,
        fontFamilyFallback: fallback,
        fontSize: size,
        fontWeight: FontWeight.w600,
        height: 1.3,
      );

  static TextStyle meta(AppTokens t, {double size = 12}) =>
      caption(t, size: size);
}

/// Carousels and lists follow the finger on a phone, and the pointer on web and
/// desktop. Flutter's default leaves the mouse out, which makes a page carousel
/// look stuck to anyone reviewing it in a browser.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => <PointerDeviceKind>{
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
        PointerDeviceKind.trackpad,
      };
}
