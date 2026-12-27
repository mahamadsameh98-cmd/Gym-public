import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/entitlements/entitlements.dart';
import '../../models/chat.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/entitlement_gate.dart';
import '../../widgets/premium_badge.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/tag.dart';
import 'chat_thread_screen.dart';

/// The member's threads.
///
/// The list is the permission check: it only ever holds providers the member is
/// subscribed to, so a coach or nutritionist with no subscription has no row and
/// nothing to open. When there are none, the screen says why rather than showing
/// an empty inbox.
class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  List<ChatThread> _threads = <ChatThread>[];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final List<ChatThread> threads = await widget.api.chatThreads();
    if (!mounted) {
      return;
    }
    setState(() {
      _threads = threads;
      _loaded = true;
    });
  }

  Future<void> _open(ChatThread thread) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => ChatThreadScreen(
          api: widget.api,
          threadId: thread.id,
          title: thread.providerName,
          subtitle: thread.providerRole,
        ),
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        // Chat is premium: the gate asks the data layer, and the list is only
        // built for a member who may open it.
        child: EntitlementGate(
          api: widget.api,
          feature: Feature.chat,
          title: 'الرسايل',
          subtitle: 'مع المدرب والأخصائي',
          onUnlock: () async {
            // Typed as Object so the interface check promotes: ApiClient and
            // GrantSource are unrelated types.
            final Object api = widget.api;
            if (api is GrantSource) {
              await api.activateGrant(Grant.premium);
            }
          },
          builder: (BuildContext _) => !_loaded
              ? Center(child: CircularProgressIndicator(color: t.action))
              : ListView(
                  padding: EdgeInsets.zero,
                  children: <Widget>[
                    const ScreenHeader(
                      title: 'الرسايل',
                      subtitle: 'مع المدرب والأخصائي',
                      trailing: PremiumBadge(),
                    ),
                    if (_threads.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(AppSpace.lg),
                        child: Text(
                          'مفيش رسايل لسه. الرسايل بتفتح لما تشترك مع مدرب أو '
                          'أخصائي تغذية.',
                          style: AppText.body(t, size: 13.5),
                        ),
                      )
                    else
                      for (final ChatThread thread in _threads) _row(t, thread),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _row(AppTokens t, ChatThread thread) {
    final bool unread = thread.unreadForMember > 0;
    return GestureDetector(
      onTap: () => _open(thread),
      child: Container(
        margin: const EdgeInsets.fromLTRB(
          AppSpace.lg,
          0,
          AppSpace.lg,
          AppSpace.sm,
        ),
        padding: const EdgeInsets.all(AppSpace.md),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: AppRadius.cardAll,
          border: Border.all(color: t.border),
        ),
        child: Row(
          children: <Widget>[
            Container(
              height: 42,
              width: 42,
              decoration: BoxDecoration(
                color: t.background,
                shape: BoxShape.circle,
                border: Border.all(color: t.border),
              ),
              alignment: Alignment.center,
              child: Text(
                _initials(thread.providerName),
                style: AppText.button(t, size: 13).copyWith(color: t.text),
              ),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        thread.providerName,
                        style: AppText.title(t, size: 14.5),
                      ),
                      Tag(label: thread.providerRole, tone: TagTone.neutral),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    thread.lastMessage,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.meta(t, size: 13).copyWith(
                      color: unread ? t.text : t.textMuted,
                      fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  _stamp(thread.lastAt),
                  style: AppText.meta(t, size: 13),
                ),
                if (unread) ...<Widget>[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: t.action,
                      borderRadius: AppRadius.pillAll,
                    ),
                    child: Text(
                      thousands(thread.unreadForMember),
                      style: AppText.caption(t, size: 13).copyWith(
                        color: t.onAction,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(width: 4),
            GymIcon(GymIcons.chevron, size: 16, color: t.textMuted, flip: true),
          ],
        ),
      ),
    );
  }

  /// The time, with the day when it is not today, so a list reads in time order.
  static String _stamp(DateTime at) {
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

  static String _initials(String name) {
    final List<String> parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) {
      return '?';
    }
    return parts.first.characters.first;
  }
}
