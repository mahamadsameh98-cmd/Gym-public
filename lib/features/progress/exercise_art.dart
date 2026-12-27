import 'dart:async';

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';

/// The exercise drawing, moving.
///
/// The library ships three frames per exercise: the start, the middle and the
/// end of the movement. Flipping between them reads as the movement itself,
/// which a single still cannot show. It is drawn here rather than shipped as a
/// GIF so the transparency stays true on the navy card and the bundle keeps the
/// same three small PNGs it already carries.
///
/// Lists keep the still: this is for the one place a member is looking at the
/// movement while he does it.
class ExerciseArt extends StatefulWidget {
  const ExerciseArt({
    super.key,
    required this.frames,
    this.size = 120,
    this.keyPrefix = 'exercise-art',
    this.step = const Duration(milliseconds: 700),
  });

  /// Asset paths, in the order they should play. One frame is a still.
  final List<String> frames;
  final double size;
  final String keyPrefix;
  final Duration step;

  @override
  State<ExerciseArt> createState() => _ExerciseArtState();
}

class _ExerciseArtState extends State<ExerciseArt> {
  int _at = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(ExerciseArt old) {
    super.didUpdateWidget(old);
    if (old.frames != widget.frames) {
      _at = 0;
      _start();
    }
  }

  void _start() {
    _timer?.cancel();
    if (widget.frames.length < 2) {
      return;
    }
    _timer = Timer.periodic(widget.step, (_) {
      if (!mounted) {
        return;
      }
      setState(() => _at = (_at + 1) % widget.frames.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    // A member who asked the system to calm animations gets the still.
    final bool calm = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final List<String> frames = widget.frames;
    final Widget picture = frames.isEmpty
        ? Icon(Icons.fitness_center,
            size: widget.size * 0.42, color: t.textMuted)
        : Image.asset(
            frames[calm ? 0 : _at],
            key: Key('${widget.keyPrefix}-${calm ? 0 : _at}'),
            width: widget.size,
            height: widget.size,
            fit: BoxFit.contain,
          );
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        child: picture,
      ),
    );
  }
}
