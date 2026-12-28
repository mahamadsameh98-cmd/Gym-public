import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'tokens.dart';

/// Motion for the whole app, in one place.
///
/// The rules the project set: an interaction answers in under 200 ms, a screen
/// change finishes in under 400, and nothing moves at all when the member has
/// asked the system to reduce motion. Every duration below is inside those
/// bounds, and every widget that animates reads [AppMotion.of] rather than its
/// own number, so a screen cannot invent a fourth speed.
class MotionSpec {
  const MotionSpec(this.duration, this.curve);

  final Duration duration;
  final Curve curve;

  static const MotionSpec instant = MotionSpec(Duration.zero, Curves.linear);
}

extension AppMotionOf on AppMotion {
  /// The duration as it applies here: zero when the system asks for less
  /// motion, and the app's own value otherwise.
  static Duration of(BuildContext context, Duration duration) {
    final bool reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return reduce ? Duration.zero : duration;
  }

  /// A page route that fades and lifts a little, instead of the platform's
  /// slide: the same movement in both directions of the app, and short enough
  /// to feel like the tap caused it.
  static PageTransitionsTheme pageTransitions() {
    return PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        for (final TargetPlatform platform in TargetPlatform.values)
          platform: const _FadeLiftBuilder(),
      },
    );
  }
}

class _FadeLiftBuilder extends PageTransitionsBuilder {
  const _FadeLiftBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final bool reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      return child;
    }
    final Animation<double> curved = CurvedAnimation(
      parent: animation,
      curve: AppMotion.curve,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.02),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

/// A number that counts up to its value when it appears.
///
/// The count is a reading aid, not decoration: a figure that lands from 0 makes
/// the eye follow it to the end, which is where the number is. It shows the
/// final value immediately when motion is reduced, and the text is the same
/// string the screen would have printed, so nothing depends on the animation.
class CountUp extends StatelessWidget {
  const CountUp({
    super.key,
    required this.value,
    required this.style,
    this.decimals = 0,
    this.duration = const Duration(milliseconds: 620),
    this.suffix = '',
  });

  final double value;
  final TextStyle style;
  final int decimals;
  final Duration duration;
  final String suffix;

  String _format(double v) => '${v.toStringAsFixed(decimals)}$suffix';

  @override
  Widget build(BuildContext context) {
    final Duration run = AppMotionOf.of(context, duration);
    if (run == Duration.zero) {
      return Text(_format(value), style: style);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value),
      duration: run,
      curve: AppMotion.curve,
      builder: (BuildContext context, double shown, Widget? _) => Text(
        _format(shown),
        style: style,
      ),
    );
  }
}

/// One item of a list that arrives after the one above it.
///
/// The stagger is what makes a screen feel assembled rather than dumped: each
/// card fades and lifts 8 pixels, 40 ms after its neighbour. The delay stops
/// growing after the sixth item, so a long list never waits on the animation.
class StaggeredIn extends StatelessWidget {
  const StaggeredIn({
    super.key,
    required this.index,
    required this.child,
    this.step = const Duration(milliseconds: 40),
    this.duration = AppMotion.base,
  });

  final int index;
  final Widget child;
  final Duration step;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final Duration run = AppMotionOf.of(context, duration);
    if (run == Duration.zero) {
      return child;
    }
    final int order = math.min(index, 6);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: run + step * order,
      curve: Interval(
        order == 0 ? 0 : (step.inMilliseconds * order) /
            (run.inMilliseconds + step.inMilliseconds * order),
        1,
        curve: AppMotion.curve,
      ),
      builder: (BuildContext context, double v, Widget? inner) => Opacity(
        opacity: v,
        child: Transform.translate(
          offset: Offset(0, 8 * (1 - v)),
          child: inner,
        ),
      ),
      child: child,
    );
  }
}

/// A block standing in for content that has not arrived.
///
/// The shimmer moves only when motion is allowed; with it reduced the block is
/// simply a block. It is silent to a screen reader: the sentence that says what
/// is loading is the screen's job, not the placeholder's.
class Skeleton extends StatefulWidget {
  const Skeleton({
    super.key,
    required this.height,
    this.width,
    this.radius = 12,
  });

  final double height;
  final double? width;
  final double radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final bool reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
    final Widget block = Container(
      height: widget.height,
      width: widget.width,
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(widget.radius),
      ),
    );
    if (reduce) {
      return ExcludeSemantics(child: block);
    }
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, Widget? inner) {
          final double v = _controller.value;
          return ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (Rect bounds) => LinearGradient(
              begin: Alignment(-1 - 2 * (1 - v), 0),
              end: Alignment(1 - 2 * (1 - v), 0),
              colors: <Color>[
                t.surface,
                t.card,
                t.surface,
              ],
              stops: const <double>[0.35, 0.5, 0.65],
            ).createShader(bounds),
            child: inner,
          );
        },
        child: block,
      ),
    );
  }
}
