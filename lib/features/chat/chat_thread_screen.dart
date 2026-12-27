import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/chat.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/premium_badge.dart';
import '../../widgets/screen_header.dart';

/// One thread with one provider.
///
/// Text only, and gated the same way the nutrition plan is: the thread exists
/// only while the member is subscribed, so an unsubscribed member never reaches
/// this screen with anything to read, and the data layer refuses a send as well.
class ChatThreadScreen extends StatefulWidget {
  const ChatThreadScreen({
    super.key,
    required this.api,
    required this.threadId,
    required this.title,
    this.subtitle,
  });

  final ApiClient api;
  final String threadId;
  final String title;
  final String? subtitle;

  @override
  State<ChatThreadScreen> createState() => _ChatThreadScreenState();
}

class _ChatThreadScreenState extends State<ChatThreadScreen> {
  final TextEditingController _body = TextEditingController();
  final ScrollController _scroll = ScrollController();
  List<ChatMessage> _messages = <ChatMessage>[];
  bool _loaded = false;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _body.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final List<ChatMessage> messages =
          await widget.api.chatMessages(widget.threadId);
      await widget.api.markChatRead(widget.threadId);
      if (!mounted) {
        return;
      }
      setState(() {
        _messages = inThreadOrder(messages);
        _loaded = true;
      });
      _toBottom();
    } on StateError catch (e) {
      if (mounted) {
        setState(() {
          _loaded = true;
          _error = e.message;
        });
      }
    }
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  Future<void> _send() async {
    final String text = _body.text.trim();
    if (text.isEmpty || _sending) {
      return;
    }
    setState(() => _sending = true);
    try {
      final ChatMessage sent = await widget.api.sendChatMessage(
        threadId: widget.threadId,
        body: text,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _messages = inThreadOrder(<ChatMessage>[..._messages, sent]);
        _body.clear();
        _sending = false;
      });
      _toBottom();
    } on StateError catch (e) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            ScreenHeader(
              title: widget.title,
              subtitle: widget.subtitle,
              trailing: const PremiumBadge(),
            ),
            Expanded(
              child: !_loaded
                  ? Center(child: CircularProgressIndicator(color: t.action))
                  : ListView.separated(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.lg,
                        AppSpace.sm,
                        AppSpace.lg,
                        AppSpace.lg,
                      ),
                      itemCount: _messages.length,
                      separatorBuilder: (BuildContext _, int __) =>
                          const SizedBox(height: AppSpace.sm),
                      itemBuilder: (BuildContext context, int index) =>
                          _bubble(t, _messages[index]),
                    ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                child: Text(
                  _error!,
                  style: TextStyle(color: t.danger, fontSize: 12.5),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.lg,
                AppSpace.sm,
                AppSpace.lg,
                AppSpace.lg,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: t.surface,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: t.border),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.md,
                        vertical: 2,
                      ),
                      child: TextField(
                        controller: _body,
                        minLines: 1,
                        maxLines: 4,
                        style: AppText.body(t, size: 14),
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          hintText: 'اكتب رسالة',
                          hintStyle: AppText.meta(t, size: 13),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  GestureDetector(
                    onTap: _sending ? null : _send,
                    child: Container(
                      height: 46,
                      width: 46,
                      decoration: BoxDecoration(
                        color: _sending ? t.surface : t.action,
                        shape: BoxShape.circle,
                      ),
                      child: GymIcon(
                        GymIcons.arrow,
                        size: 18,
                        color: _sending ? t.textFaint : t.onAction,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The time, with the day when it is not today.
  ///
  /// A bare clock on every bubble makes a thread read out of order: 19:36 then
  /// 21:36 then 17:36 looks shuffled until the day is on the line.
  String _stamp(DateTime at) {
    final String clock = '${at.hour.toString().padLeft(2, '0')}:'
        '${at.minute.toString().padLeft(2, '0')}';
    final DateTime now = DateTime.now();
    final DateTime day = DateTime(at.year, at.month, at.day);
    final DateTime today = DateTime(now.year, now.month, now.day);
    final int days = today.difference(day).inDays;
    if (days == 0) {
      return clock;
    }
    if (days == 1) {
      return 'أمس $clock';
    }
    return '${dayMonth(at)} · $clock';
  }

  Widget _bubble(AppTokens t, ChatMessage m) {
    final bool mine = m.isMine;
    return Align(
      alignment: mine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 300),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.md,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: mine ? t.action : t.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: mine ? t.action : t.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              m.body,
              style: AppText.body(t, size: 14).copyWith(
                color: mine ? t.onAction : t.text,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  _stamp(m.sentAt),
                  style: AppText.meta(t, size: 13).copyWith(
                    color:
                        mine ? t.onAction.withValues(alpha: 0.75) : t.textMuted,
                  ),
                ),
                if (mine) ...<Widget>[
                  const SizedBox(width: 6),
                  GymIcon(
                    m.isRead ? GymIcons.check : GymIcons.clock,
                    size: 12,
                    color: m.isRead
                        ? t.onAction
                        : t.onAction.withValues(alpha: 0.75),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
