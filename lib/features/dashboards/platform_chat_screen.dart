import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/platform_chat.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

/// The platform's thread with one gym.
///
/// Two parties: the owner and that gym. What is stored on the device is
/// ciphertext, applied in one place; this screen only reads and writes words.
class PlatformChatScreen extends StatefulWidget {
  const PlatformChatScreen({
    super.key,
    required this.api,
    required this.gymId,
    required this.title,
  });

  final ApiClient api;
  final String gymId;
  final String title;

  @override
  State<PlatformChatScreen> createState() => _PlatformChatScreenState();
}

class _PlatformChatScreenState extends State<PlatformChatScreen> {
  final TextEditingController _text = TextEditingController();
  late Future<List<PlatformChatMessage>> _thread =
      widget.api.platformThread(widget.gymId);
  bool _busy = false;
  String _error = '';

  Future<void> _send() async {
    final String body = _text.text.trim();
    if (body.isEmpty || _busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.api.sendPlatformMessage(gymId: widget.gymId, body: body);
      if (!mounted) return;
      _text.clear();
      setState(() {
        _error = '';
        _thread = widget.api.platformThread(widget.gymId);
      });
    } on StateError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<PlatformChatMessage>>(
          future: _thread,
          builder: (BuildContext context,
              AsyncSnapshot<List<PlatformChatMessage>> snap) {
            final List<PlatformChatMessage>? rows = snap.data;
            return ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                ScreenHeader(
                  title: widget.title,
                  subtitle: 'محادثة بين المنصة والجيم',
                ),
                if (rows == null)
                  Center(child: CircularProgressIndicator(color: t.action))
                else if (rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SurfaceCard(
                      child: Text('لسه مفيش رسايل. ابدأ إنت.',
                          key: const Key('platform-chat-empty'),
                          style: AppText.meta(t, size: 13)),
                    ),
                  )
                else
                  for (final PlatformChatMessage m in rows)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: SurfaceCard(
                        color: m.side == ChatSide.owner ? t.tintAlt : null,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    m.side == ChatSide.owner
                                        ? 'المنصة'
                                        : 'الجيم',
                                    style: AppText.meta(t, size: 13),
                                  ),
                                ),
                                Text(fullDate(m.at),
                                    style: AppText.meta(t, size: 13)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(m.body, style: AppText.body(t, size: 13.5)),
                          ],
                        ),
                      ),
                    ),
                if (_error.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Text(_error,
                        key: const Key('platform-chat-error'),
                        style: AppText.meta(t, size: 13)
                            .copyWith(color: t.danger)),
                  ),
                const SizedBox(height: 80),
              ],
            );
          },
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        decoration: BoxDecoration(
          color: t.background,
          border: Border(top: BorderSide(color: t.border)),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: const Key('platform-chat-field'),
                  controller: _text,
                  style: AppText.body(t, size: 13.5),
                  decoration: InputDecoration(
                    hintText: 'اكتب رسالة',
                    hintStyle: AppText.meta(t, size: 13),
                    filled: true,
                    fillColor: t.card,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: AppRadius.cardAll,
                      borderSide: BorderSide(color: t.border),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                key: const Key('platform-chat-send'),
                onPressed: _busy ? null : _send,
                icon: Icon(Icons.send, color: t.action),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
