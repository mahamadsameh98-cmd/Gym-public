import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import '../../models/ad.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';

/// The full-screen ad, opened after sign-in once the member is in the app.
///
/// It cannot be closed for the first five seconds and there is no skip: the
/// close control appears when the gate opens. A video plays with sound by
/// default, and the speaker control at the top mutes it and brings it back.
class FullScreenAdScreen extends StatefulWidget {
  const FullScreenAdScreen({
    super.key,
    required this.ad,
    required this.onOpenTarget,
    this.gateSeconds = 5,
  });

  final SponsoredAd ad;

  /// Runs when the member taps the ad. The caller owns where an in-app target
  /// goes; an external one leaves the app here, straight away.
  final void Function(SponsoredAd ad) onOpenTarget;

  /// Seconds before the close control exists. The parent's number is five.
  final int gateSeconds;

  @override
  State<FullScreenAdScreen> createState() => _FullScreenAdScreenState();
}

class _FullScreenAdScreenState extends State<FullScreenAdScreen> {
  Timer? _gate;
  int _left = 0;
  bool _canClose = false;
  bool _muted = false;
  VideoPlayerController? _video;

  @override
  void initState() {
    super.initState();
    _left = widget.gateSeconds;
    _gate = Timer.periodic(const Duration(seconds: 1), (Timer t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() {
        _left--;
        if (_left <= 0) {
          _canClose = true;
          t.cancel();
        }
      });
    });
    if (widget.ad.media == AdMedia.video && widget.ad.videoUrl.isNotEmpty) {
      _startVideo();
    }
  }

  Future<void> _startVideo() async {
    final VideoPlayerController c =
        VideoPlayerController.networkUrl(Uri.parse(widget.ad.videoUrl));
    _video = c;
    try {
      await c.initialize();
      // Sound by default: an ad that arrives muted is an ad nobody hears.
      await c.setVolume(1);
      await c.setLooping(true);
      await c.play();
      if (mounted) {
        setState(() {});
      }
    } on Object {
      // A video that will not load leaves the poster and the words, never a
      // black screen with no way out.
      if (mounted) {
        setState(() => _video = null);
      }
    }
  }

  Future<void> _toggleSound() async {
    final VideoPlayerController? c = _video;
    if (c == null) {
      return;
    }
    setState(() => _muted = !_muted);
    await c.setVolume(_muted ? 0 : 1);
  }

  @override
  void dispose() {
    _gate?.cancel();
    _video?.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    final SponsoredAd ad = widget.ad;
    if (ad.target.leavesApp && ad.targetRef.isNotEmpty) {
      // An external target opens straight away: no warning screen between the
      // tap and the page.
      await launchUrl(Uri.parse(ad.targetRef),
          mode: LaunchMode.externalApplication);
      return;
    }
    widget.onOpenTarget(ad);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final SponsoredAd ad = widget.ad;
    return PopScope(
      // No way out before the gate opens: not the back gesture, not a tap
      // outside, not a drag.
      canPop: _canClose,
      child: Scaffold(
        backgroundColor: t.background,
        body: SafeArea(
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: _Media(ad: ad, video: _video, tokens: t),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        Colors.black.withValues(alpha: 0.55),
                        Colors.black.withValues(alpha: 0.15),
                        Colors.black.withValues(alpha: 0.75),
                      ],
                    ),
                  ),
                ),
              ),
              // The speaker sits at the top of the card, on the media itself.
              if (ad.media == AdMedia.video)
                PositionedDirectional(
                  top: 12,
                  start: 12,
                  child: _CircleButton(
                    key: const Key('ad-speaker'),
                    icon: _muted ? Icons.volume_off : Icons.volume_up,
                    tooltip: _muted ? 'شغّل الصوت' : 'اكتم الصوت',
                    onPressed: _toggleSound,
                  ),
                ),
              if (_canClose)
                PositionedDirectional(
                  top: 12,
                  end: 12,
                  child: _CircleButton(
                    key: const Key('ad-close'),
                    icon: Icons.close,
                    tooltip: 'اقفل',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              PositionedDirectional(
                start: 20,
                end: 20,
                bottom: 24,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      ad.gymName,
                      style: AppText.label(t, size: 13).copyWith(
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      ad.headline,
                      style: AppText.title(t, size: 24)
                          .copyWith(color: Colors.white),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      ad.offer,
                      style: AppText.meta(t, size: 13)
                          .copyWith(color: Colors.white.withValues(alpha: 0.9)),
                    ),
                    const SizedBox(height: 14),
                    AppButton(
                      key: const Key('ad-open'),
                      label: 'شوف العرض',
                      onPressed: _open,
                    ),
                    const SizedBox(height: 6),
                    if (!_canClose)
                      Text(
                        'هيتقفل بعد $_left ثواني',
                        key: const Key('ad-gate'),
                        style: AppText.caption(t, size: 13).copyWith(
                          color: Colors.white.withValues(alpha: 0.75),
                        ),
                      ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.35),
                        borderRadius: AppRadius.pillAll,
                      ),
                      child: Text(
                        'إعلان مدفوع',
                        style: AppText.caption(t, size: 13).copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Media extends StatelessWidget {
  const _Media({required this.ad, required this.video, required this.tokens});

  final SponsoredAd ad;
  final VideoPlayerController? video;
  final AppTokens tokens;

  @override
  Widget build(BuildContext context) {
    final VideoPlayerController? c = video;
    if (ad.media == AdMedia.video && c != null && c.value.isInitialized) {
      return FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: c.value.size.width,
          height: c.value.size.height,
          child: VideoPlayer(c),
        ),
      );
    }
    if (ad.imageUrl.isNotEmpty) {
      return Image.network(
        ad.imageUrl,
        fit: BoxFit.cover,
        errorBuilder: (BuildContext _, Object __, StackTrace? ___) =>
            _Poster(tokens: tokens),
      );
    }
    return _Poster(tokens: tokens);
  }
}

/// A picture that did not load still leaves an ad that reads.
class _Poster extends StatelessWidget {
  const _Poster({required this.tokens});

  final AppTokens tokens;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: <Color>[tokens.action, tokens.background],
        ),
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.45),
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        icon: Icon(icon, size: 20, color: Colors.white),
        onPressed: onPressed,
      ),
    );
  }
}

/// Opens the full-screen ad. Not dismissible from outside: the screen itself
/// owns the gate.
Future<void> showFullScreenAd(
  BuildContext context,
  SponsoredAd ad, {
  required void Function(SponsoredAd ad) onOpenTarget,
  int gateSeconds = 5,
}) {
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: true,
      barrierDismissible: false,
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (BuildContext _, Animation<double> __, Animation<double> ___) =>
          FullScreenAdScreen(
        ad: ad,
        onOpenTarget: onOpenTarget,
        gateSeconds: gateSeconds,
      ),
      transitionsBuilder: (BuildContext _, Animation<double> a,
              Animation<double> __, Widget child) =>
          FadeTransition(opacity: a, child: child),
    ),
  );
}
