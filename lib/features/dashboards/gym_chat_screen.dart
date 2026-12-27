import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../models/chat.dart';
import '../../models/gym_offer.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

/// The gym's side of the member threads.
///
/// A thread exists while that member's subscription to this gym is running.
/// The list comes from the subscriptions, so a member whose membership ended
/// is simply not here, and a send to him is refused by the same check.
class GymChatScreen extends StatefulWidget {
  const GymChatScreen({
    super.key,
    required this.api,
    required this.gymId,
    this.gymName = '',
  });

  final ApiClient api;
  final String gymId;
  final String gymName;

  @override
  State<GymChatScreen> createState() => _GymChatScreenState();
}

class _GymChatScreenState extends State<GymChatScreen> {
  List<ChatThread>? _threads;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final List<ChatThread> threads =
          await widget.api.gymChatThreads(widget.gymId);
      if (mounted) {
        setState(() => _threads = threads);
      }
    } on StateError catch (e) {
      if (mounted) {
        setState(() => _error = e.message);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      appBar: AppBar(title: const Text('رسايل الأعضاء')),
      body: _error != null
          ? Padding(
              padding: const EdgeInsets.all(AppSpace.lg),
              child: Text(_error!,
                  style: AppText.caption(t, size: 13).copyWith(color: t.danger)),
            )
          : _threads == null
              ? Center(child: CircularProgressIndicator(color: t.action))
              : ListView(
                  padding: const EdgeInsets.only(bottom: AppSpace.lg),
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                          AppSpace.lg, AppSpace.sm, AppSpace.lg, 0),
                      child: Text(
                        'المحادثة بتفتح لما العضو يشترك في الجيم، وبتقفل لما '
                        'اشتراكه يخلص.',
                        style: AppText.caption(t, size: 13),
                      ),
                    ),
                    if (_threads!.isEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                            AppSpace.lg, AppSpace.md, AppSpace.lg, 0),
                        child: Text(
                          'مفيش عضو مشترك دلوقتي، فمفيش محادثات.',
                          key: const Key('gym-chat-empty'),
                          style: AppText.caption(t, size: 13),
                        ),
                      ),
                    for (final ChatThread thread in _threads!)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                            AppSpace.lg, AppSpace.sm, AppSpace.lg, 0),
                        child: SurfaceCard(
                          key: Key('gym-chat-${thread.id}'),
                          onTap: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (BuildContext _) => GymChatThreadScreen(
                                  api: widget.api,
                                  gymId: widget.gymId,
                                  threadId: thread.id,
                                  memberName: thread.providerName,
                                ),
                              ),
                            );
                            await _load();
                          },
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(thread.providerName,
                                        style: AppText.label(t, size: 14)),
                                    const SizedBox(height: 3),
                                    Text(
                                      thread.lastMessage,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppText.meta(t, size: 13),
                                    ),
                                  ],
                                ),
                              ),
                              if (thread.unreadForMember > 0)
                                Tag(
                                  label: '${thread.unreadForMember}',
                                  tone: TagTone.action,
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
    );
  }
}

/// One member's thread, as the gym writes in it.
class GymChatThreadScreen extends StatefulWidget {
  const GymChatThreadScreen({
    super.key,
    required this.api,
    required this.gymId,
    required this.threadId,
    required this.memberName,
  });

  final ApiClient api;
  final String gymId;
  final String threadId;
  final String memberName;

  @override
  State<GymChatThreadScreen> createState() => _GymChatThreadScreenState();
}

class _GymChatThreadScreenState extends State<GymChatThreadScreen> {
  final TextEditingController _body = TextEditingController();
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
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final List<ChatMessage> messages =
          await widget.api.gymChatMessages(widget.threadId);
      if (mounted) {
        setState(() {
          _messages = inThreadOrder(messages);
          _loaded = true;
        });
      }
    } on StateError catch (e) {
      if (mounted) {
        setState(() {
          _loaded = true;
          _error = e.message;
        });
      }
    }
  }

  Future<void> _send() async {
    final String text = _body.text.trim();
    if (text.isEmpty || _sending) {
      return;
    }
    setState(() => _sending = true);
    try {
      final ChatMessage sent = await widget.api.sendGymChatMessage(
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
        _error = null;
      });
    } on StateError catch (e) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = e.message;
        });
      }
    }
  }

  /// One of the gym's own offers, sent into the thread as a message the member
  /// reads there. He still sees the offer on the gym's page; this is a pointer
  /// to it, not a second copy of it.
  Future<void> _sendOffer() async {
    final List<GymOffer> offers = await widget.api.providerOffers(widget.gymId);
    if (!mounted) {
      return;
    }
    if (offers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لسه مفيش عروض مكتوبة في الجيم ده.')),
      );
      return;
    }
    final GymOffer? chosen = await showModalBottomSheet<GymOffer>(
      context: context,
      builder: (BuildContext context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: <Widget>[
            const ListTile(title: Text('ابعت عرض')),
            for (final GymOffer o in offers)
              ListTile(
                key: Key('chat-offer-${o.id}'),
                title: Text(o.title),
                subtitle: o.priceAfter > 0 ? Text(egp(o.priceAfter)) : null,
                onTap: () => Navigator.of(context).pop(o),
              ),
          ],
        ),
      ),
    );
    if (chosen == null || !mounted) {
      return;
    }
    try {
      final ChatMessage sent = await widget.api.sendGymOfferInChat(
        threadId: widget.threadId,
        offerId: chosen.id,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _messages = inThreadOrder(<ChatMessage>[..._messages, sent]);
        _error = null;
      });
    } on StateError catch (e) {
      if (mounted) {
        setState(() => _error = e.message);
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
            ScreenHeader(title: widget.memberName, subtitle: 'عضو مشترك'),
            Expanded(
              child: !_loaded
                  ? Center(child: CircularProgressIndicator(color: t.action))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(
                          AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.lg),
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
                child: Text(_error!,
                    style: TextStyle(color: t.danger, fontSize: 12.5)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.lg),
              child: Column(
                children: <Widget>[
                  TextButton.icon(
                    key: const Key('gym-chat-send-offer'),
                    onPressed: _sendOffer,
                    icon: GymIcon(GymIcons.card, size: 16, color: t.action),
                    label: Text('ابعت عرض',
                        style: AppText.label(t, size: 13).copyWith(
                            color: t.action)),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  Row(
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
                              horizontal: AppSpace.md, vertical: 2),
                          child: TextField(
                            key: const Key('gym-chat-input'),
                            controller: _body,
                            minLines: 1,
                            maxLines: 4,
                            style: AppText.body(t, size: 14),
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _send(),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              hintText: 'اكتب رسالة للعضو',
                              hintStyle: AppText.meta(t, size: 13),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpace.sm),
                      GestureDetector(
                        key: const Key('gym-chat-send'),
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
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bubble(AppTokens t, ChatMessage m) {
    // From the gym's side the gym's own messages sit on the left of the
    // reading direction, so the two sides never look like one voice.
    final bool mine = !m.isMine;
    return Align(
      alignment: mine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 300),
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.md, vertical: 10),
        decoration: BoxDecoration(
          color: mine ? t.action : t.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: mine ? t.action : t.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (m.isOffer)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  'عرض من الجيم',
                  style: AppText.meta(t, size: 13).copyWith(
                    color: mine ? t.onAction : t.textMuted,
                  ),
                ),
              ),
            Text(
              m.body,
              style: AppText.body(t, size: 14)
                  .copyWith(color: mine ? t.onAction : t.text),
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
                // The tick is only on the gym's own lines: it says whether the
                // member has opened this one.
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

  /// The time, with the day when it is not today: the same stamp the member's
  /// side prints, so the two halves of one conversation read the same.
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
}
