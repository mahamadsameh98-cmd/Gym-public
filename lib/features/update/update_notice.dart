import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/update_source.dart';
import '../../models/app_update.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/surface_card.dart';

/// A quiet card that only exists when a source reports a newer build.
///
/// While the app is a test build the tap opens the owner's download link and
/// Android asks for the usual install confirmation. Once it is published the
/// same tap opens the Play listing. Both come from the source, never from the
/// app.
class UpdateNotice extends StatefulWidget {
  const UpdateNotice({
    super.key,
    this.source = const NoUpdateSource(),
    this.currentCode = 2024,
    this.onOpen,
  });

  final UpdateSource source;
  final int currentCode;

  /// Overridden in tests so a tap is observed without launching anything.
  final Future<bool> Function(Uri uri)? onOpen;

  @override
  State<UpdateNotice> createState() => _UpdateNoticeState();
}

class _UpdateNoticeState extends State<UpdateNotice> {
  AppUpdate? _update;
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final AppUpdate? found = await widget.source.check();
      if (!mounted) return;
      setState(() {
        _update = found != null && found.isNewerThan(widget.currentCode)
            ? found
            : null;
      });
    } catch (_) {
      // A failed check says nothing to the member: no notice is better than a
      // wrong one.
    }
  }

  Future<void> _open(AppUpdate update) async {
    if (!update.linkUsable) {
      setState(() => _message = 'لينك التحديث مش صالح. كلّم الدعم.');
      return;
    }
    setState(() => _busy = true);
    final Uri uri = Uri.parse(update.url);
    final bool opened = widget.onOpen != null
        ? await widget.onOpen!(uri)
        : await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!opened) _message = 'مقدرناش نفتح لينك التحديث. جرّب تاني.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppUpdate? update = _update;
    if (update == null) return const SizedBox.shrink();
    final AppTokens t = TokensScope.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('فيه نسخة جديدة', style: AppText.h2(t, size: 16)),
            const SizedBox(height: 4),
            Text(
              'النسخة ${update.versionName} متاحة. '
              '${update.fromStore ? 'افتحها من جوجل بلاي.' : 'نزّلها وثبّتها فوق النسخة اللي معاك.'}',
              style: AppText.body(t),
            ),
            if (update.notes.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(update.notes, style: AppText.meta(t)),
            ],
            const SizedBox(height: 10),
            AppButton(
              label: update.fromStore ? 'افتح جوجل بلاي' : 'نزّل التحديث',
              busy: _busy,
              onPressed: () => _open(update),
            ),
            if (_message != null) ...<Widget>[
              const SizedBox(height: 6),
              Text(_message!, style: AppText.meta(t)),
            ],
          ],
        ),
      ),
    );
  }
}
