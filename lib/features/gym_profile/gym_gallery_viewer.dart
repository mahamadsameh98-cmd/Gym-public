import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../models/gym_gallery.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';

/// One of a gym's photos, on the whole screen.
///
/// Black behind the picture, the photo edge to edge and swipeable, and nothing
/// else competing with it: this is the screen a member opens to look at the
/// place before he goes. Pinch and drag zoom in, because a gym's photo of its
/// floor is the one thing people zoom into.
class GymGalleryViewer extends StatefulWidget {
  const GymGalleryViewer({
    super.key,
    required this.photos,
    this.initialIndex = 0,
  });

  final List<GymPhoto> photos;
  final int initialIndex;

  @override
  State<GymGalleryViewer> createState() => _GymGalleryViewerState();
}

class _GymGalleryViewerState extends State<GymGalleryViewer> {
  late final PageController _pages = PageController(
    initialPage: widget.initialIndex.clamp(0, widget.photos.length - 1),
  );
  late int _index = widget.initialIndex.clamp(0, widget.photos.length - 1);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final int total = widget.photos.length;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: <Widget>[
            PageView.builder(
              controller: _pages,
              itemCount: total,
              onPageChanged: (int i) => setState(() => _index = i),
              itemBuilder: (BuildContext context, int i) {
                return _ZoomablePage(bytes: widget.photos[i].bytes);
              },
            ),
            PositionedDirectional(
              top: AppSpace.sm,
              start: AppSpace.sm,
              child: _RoundButton(
                label: 'رجوع',
                onTap: () => Navigator.of(context).maybePop(),
                child: GymIcon(
                  GymIcons.chevron,
                  size: 20,
                  color: Colors.white,
                  // The same back arrow the page headers carry: it points the
                  // way out on both directions rather than flipping with the
                  // page.
                  flip: true,
                ),
              ),
            ),
            if (total > 1)
              PositionedDirectional(
                top: AppSpace.sm,
                end: AppSpace.sm,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.md,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  // Digits of two numbers read left to right on every phone,
                  // so the counter is told its direction instead of taking the
                  // page's.
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      '${_index + 1} / $total',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.child,
    required this.label,
    required this.onTap,
  });

  final Widget child;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: Colors.black.withValues(alpha: 0.55),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// One photo, zoomable, in a page that can also be swiped.
///
/// Dragging only pans once the photo is zoomed in. At fit-to-screen a pan would
/// eat the swipe and the next photo would be unreachable, which is the whole
/// reason this is not a bare InteractiveViewer.
class _ZoomablePage extends StatefulWidget {
  const _ZoomablePage({required this.bytes});

  final Uint8List bytes;

  @override
  State<_ZoomablePage> createState() => _ZoomablePageState();
}

class _ZoomablePageState extends State<_ZoomablePage> {
  final TransformationController _zoom = TransformationController();
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _zoom.addListener(_onZoom);
  }

  void _onZoom() {
    final bool zoomed = _zoom.value.getMaxScaleOnAxis() > 1.01;
    if (zoomed != _zoomed && mounted) {
      setState(() => _zoomed = zoomed);
    }
  }

  @override
  void dispose() {
    _zoom.removeListener(_onZoom);
    _zoom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return InteractiveViewer(
      transformationController: _zoom,
      minScale: 1,
      maxScale: 4,
      panEnabled: _zoomed,
      // Fills the screen and letterboxes inside it: a photo laid out at its
      // own pixel size shows up as a stamp in the middle of the black.
      child: SizedBox.expand(
        child: Image.memory(
          widget.bytes,
          fit: BoxFit.contain,
          gaplessPlayback: true,
          errorBuilder: (BuildContext _, Object __, StackTrace? ___) =>
              const SizedBox.shrink(),
        ),
      ),
    );
  }
}
