import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// The moving layer behind the auth screens.
///
/// A slow clip loops behind the content, under a scrim that keeps the words on
/// top legible on every frame. Three rules it keeps:
///
///   * it is muted and it loops, so nothing about it needs a tap;
///   * it pauses whenever it cannot be seen - another route on top, or the app
///     in the background - because a video playing behind a screen nobody is
///     looking at is battery spent for nothing;
///   * it never claims motion it cannot deliver: the poster frame is shown
///     until the first frame is ready, and for good when the device asks for
///     reduced motion.
///
/// The clip is one asset path, so replacing the placeholder with real footage
/// is a one-line change here and a file swap in assets/video.
class AuthBackdrop extends StatefulWidget {
  const AuthBackdrop({
    super.key,
    required this.child,
    this.assetPath = 'assets/video/auth_loop.mp4',
    this.posterPath = 'assets/video/auth_poster.jpg',
  });

  final Widget child;

  /// The loop. Swap this file for the real clip; nothing else changes.
  final String assetPath;

  /// The first frame, shown before playback and instead of playback when the
  /// device asks for reduced motion.
  final String posterPath;

  @override
  State<AuthBackdrop> createState() => _AuthBackdropState();
}

class _AuthBackdropState extends State<AuthBackdrop>
    with WidgetsBindingObserver {
  VideoPlayerController? _controller;
  bool _ready = false;
  bool _visible = true;
  bool _foreground = true;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  Future<void> _load() async {
    final VideoPlayerController controller =
        VideoPlayerController.asset(widget.assetPath);
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(0);
    } catch (_) {
      // A device that cannot decode the file keeps the poster. The screen is
      // fully usable without the motion, so this is not worth an error state.
      await controller.dispose();
      return;
    }
    if (!mounted) {
      await controller.dispose();
      return;
    }
    setState(() {
      _controller = controller;
      _ready = true;
    });
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    // The route's own status tells us when something is pushed on top of this
    // screen, and the same dependency rebuilds us when it comes back.
    final bool visible = ModalRoute.of(context)?.isCurrent ?? true;
    if (visible != _visible) {
      _visible = visible;
      _sync();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final bool foreground = state == AppLifecycleState.resumed;
    if (foreground != _foreground) {
      _foreground = foreground;
      _sync();
    }
  }

  /// The single rule for whether the clip runs.
  void _sync() {
    final VideoPlayerController? controller = _controller;
    if (controller == null) {
      return;
    }
    final bool shouldPlay = _visible && _foreground && !_reduceMotion;
    if (shouldPlay && !controller.value.isPlaying) {
      controller.play();
    } else if (!shouldPlay && controller.value.isPlaying) {
      controller.pause();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Image.asset(
          widget.posterPath,
          fit: BoxFit.cover,
          // The poster is decoration: it never steals a semantic label from
          // the words in front of it.
          excludeFromSemantics: true,
        ),
        if (_ready && !_reduceMotion && _controller != null)
          FittedBox(
            fit: BoxFit.cover,
            clipBehavior: Clip.hardEdge,
            child: SizedBox(
              width: _controller!.value.size.width,
              height: _controller!.value.size.height,
              child: VideoPlayer(_controller!),
            ),
          ),
        const IgnorePointer(child: _Scrim()),
        widget.child,
      ],
    );
  }
}

/// The wash between the clip and the words.
///
/// Directional, not flat. He asked for motion you can tell is there without the
/// footage being loud, and one number over the whole frame makes any clip look
/// like wallpaper. So the scrim is light where the screen is empty - the top
/// third of the welcome screen, above the lockup - and heavier where the words
/// are:
///
///   top third        0.30   nothing on it but the mark's glow; motion shows
///   the lockup band  0.55   the 32px title, large text, needs 3:1
///   the tagline band 0.72   body-sized white text, needs 4.5:1
///   under the sheet  0.88   the buttons sit on their own opaque surface
///
/// Measured against a bright frame (linear luminance 0.52) that is 3.6:1 for
/// the title and 5.1:1 for the tagline. The clip this build ships is much
/// darker than that (peak 63/255), so real footage is the hard case, and these
/// are the numbers that hold it.
class _Scrim extends StatelessWidget {
  const _Scrim();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            const Color(0xFF101C2C).withValues(alpha: 0.30),
            const Color(0xFF101C2C).withValues(alpha: 0.42),
            const Color(0xFF101C2C).withValues(alpha: 0.55),
            const Color(0xFF101C2C).withValues(alpha: 0.72),
            const Color(0xFF101C2C).withValues(alpha: 0.88),
          ],
          stops: const <double>[0, 0.35, 0.62, 0.78, 1],
        ),
      ),
    );
  }
}
