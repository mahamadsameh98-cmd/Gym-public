import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/gym_gallery.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/gallery_photo.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/tag.dart';
import 'gym_gallery_viewer.dart';

/// The gym's own gallery: add, remove, reorder, and pick the cover.
///
/// Every change is written as it is made, because the member's page is the same
/// record: a gym that adds a photo and forgets to press save has published
/// nothing, and would have no way of knowing.
class GymGalleryManager extends StatefulWidget {
  const GymGalleryManager({
    super.key,
    required this.api,
    required this.gymId,
  });

  final ApiClient api;
  final String gymId;

  @override
  State<GymGalleryManager> createState() => _GymGalleryManagerState();
}

class _GymGalleryManagerState extends State<GymGalleryManager> {
  GymGallery _gallery = GymGallery.empty;
  bool _loading = true;
  bool _busy = false;
  String _message = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final GymGallery gallery = await widget.api.gymGallery(widget.gymId);
    if (!mounted) {
      return;
    }
    setState(() {
      _gallery = gallery;
      _loading = false;
    });
  }

  Future<void> _save(GymGallery next) async {
    final GymGallery before = _gallery;
    setState(() {
      _gallery = next;
      _busy = true;
      _message = '';
    });
    try {
      await widget.api.saveGymGallery(widget.gymId, next);
    } catch (_) {
      if (!mounted) {
        return;
      }
      // The screen goes back to what is actually stored: a list that shows a
      // change the device refused is a list that lies.
      setState(() {
        _gallery = before;
        _message = 'مقدرناش نحفظ. جرّب تاني.';
      });
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _add() async {
    final List<Uint8List> picked = await pickGalleryPhotos(context);
    if (picked.isEmpty || !mounted) {
      return;
    }
    GymGallery next = _gallery;
    for (final Uint8List raw in picked) {
      final Uint8List bytes = await prepareGalleryPhoto(raw);
      next = next.withPhoto(GymPhoto(id: newPhotoId(), bytes: bytes));
    }
    if (!mounted) {
      return;
    }
    await _save(next);
    if (mounted && _message.isEmpty) {
      setState(() => _message = picked.length == 1
          ? 'الصورة اتحطت على صفحتك.'
          : '${picked.length} صور اتحطوا على صفحتك.');
    }
  }

  Future<void> _remove(GymPhoto photo) async {
    final bool? yes = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        final AppTokens t = TokensScope.of(dialogContext);
        return AlertDialog(
          backgroundColor: t.elevated,
          title: Text('تحذف الصورة؟', style: AppText.h2(t, size: 18)),
          content: Text(
            'بتتشال من صفحة الجيم على الجهاز. مفيش تراجع.',
            style: AppText.body(t, size: 14),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('سيبها'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text('احذف', style: TextStyle(color: t.danger)),
            ),
          ],
        );
      },
    );
    if (yes != true || !mounted) {
      return;
    }
    await _save(_gallery.without(photo.id));
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            ScreenHeader(title: 'صور الجيم'),
            Expanded(
              child: _loading
                  ? Center(child: CircularProgressIndicator(color: t.action))
                  : _body(t),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(AppTokens t) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        AppSpace.sm,
        AppSpace.lg,
        AppSpace.xxl,
      ),
      children: <Widget>[
        Text(
          'الترتيب اللي بتشوفه هنا هو الترتيب اللي العضو هيشوفه. الغلاف هو الصورة اللي صفحتك بتفتح عليها.',
          style: AppText.caption(t, size: 12),
        ),
        const SizedBox(height: AppSpace.md),
        if (_gallery.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xl),
            child: Column(
              children: <Widget>[
                GymIcon(GymIcons.addPhoto, color: t.textMuted, size: 30),
                const SizedBox(height: AppSpace.sm),
                Text('مفيش صور لسه.', style: AppText.body(t, size: 14)),
              ],
            ),
          )
        else ...<Widget>[
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: true,
            itemCount: _gallery.photos.length,
            onReorder: (int oldIndex, int newIndex) {
              _save(_gallery.reordered(oldIndex, newIndex));
            },
            itemBuilder: (BuildContext context, int index) {
              final GymPhoto photo = _gallery.photos[index];
              return _PhotoRow(
                key: ValueKey<String>(photo.id),
                photo: photo,
                index: index,
                isCover: _gallery.isCover(photo.id),
                busy: _busy,
                onMakeCover: () => _save(_gallery.withCover(photo.id)),
                onRemove: () => _remove(photo),
                onOpen: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (BuildContext _) => GymGalleryViewer(
                      photos: _gallery.photos,
                      initialIndex: index,
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            'اضغط مطوّل على الصورة واسحبها عشان تغيّر ترتيبها.',
            style: AppText.caption(t, size: 11),
          ),
        ],
        const SizedBox(height: AppSpace.lg),
        AppButton(
          label: 'أضف صور',
          leading: GymIcons.addPhoto,
          arrow: false,
          onPressed: _busy ? null : _add,
        ),
        if (_message.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpace.md),
          Text(_message, style: AppText.caption(t, size: 12)),
        ],
      ],
    );
  }
}

class _PhotoRow extends StatelessWidget {
  const _PhotoRow({
    super.key,
    required this.photo,
    required this.index,
    required this.isCover,
    required this.busy,
    required this.onMakeCover,
    required this.onRemove,
    required this.onOpen,
  });

  final GymPhoto photo;
  final int index;
  final bool isCover;
  final bool busy;
  final VoidCallback onMakeCover;
  final VoidCallback onRemove;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
      child: Row(
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: SizedBox(
              width: 72,
              height: 72,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  Image.memory(
                    photo.bytes,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder:
                        (BuildContext _, Object __, StackTrace? ___) =>
                            ColoredBox(color: t.elevated),
                  ),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(onTap: onOpen),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (isCover)
                  const Tag(label: 'الغلاف', tone: TagTone.accent)
                else
                  TextButton(
                    onPressed: busy ? null : onMakeCover,
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 32),
                      alignment: AlignmentDirectional.centerStart,
                    ),
                    child: Text(
                      'خليها الغلاف',
                      style: AppText.body(t, size: 13)
                          .copyWith(color: t.action),
                    ),
                  ),
                Text(
                  'صورة ${index + 1}',
                  style: AppText.caption(t, size: 11),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: busy ? null : onRemove,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
              minimumSize: const Size(0, 36),
            ),
            child: Text(
              'احذف',
              style: AppText.body(t, size: 13).copyWith(color: t.danger),
            ),
          ),
        ],
      ),
    );
  }
}
