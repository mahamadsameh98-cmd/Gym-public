import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/inbody/inbody_share_store.dart';
import '../../models/chat.dart';
import '../../models/inbody.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';

/// Who the reading goes to.
///
/// It sends into the member's own threads with the providers he already has a
/// subscription with, so the list itself is the permission check: a provider he
/// has no thread with cannot be picked. Sending is his tap, every time.
class InBodySendScreen extends StatefulWidget {
  const InBodySendScreen({
    super.key,
    required this.api,
    required this.memberId,
    required this.reading,
  });

  final ApiClient api;
  final String memberId;
  final InBodyReading reading;

  @override
  State<InBodySendScreen> createState() => _InBodySendScreenState();
}

class _InBodySendScreenState extends State<InBodySendScreen> {
  late Future<List<ChatThread>> _threads = widget.api.chatThreads();
  InBodyShareChoice _choice = const InBodyShareChoice();
  bool _loaded = false;
  bool _sending = false;
  String _error = '';
  int _sent = 0;

  @override
  void initState() {
    super.initState();
    _loadChoice();
  }

  Future<void> _loadChoice() async {
    final InBodyShareChoice choice =
        await widget.api.inBodyShare(widget.memberId);
    if (!mounted) {
      return;
    }
    setState(() {
      _choice = choice;
      _loaded = true;
    });
  }

  void _toggle(String providerId) {
    final List<String> next = List<String>.of(_choice.providerIds);
    if (next.contains(providerId)) {
      next.remove(providerId);
    } else {
      next.add(providerId);
    }
    setState(() {
      _choice = InBodyShareChoice(providerIds: next, cadence: _choice.cadence);
    });
  }

  /// The words that land in his thread: the reading, not a link and not a
  /// number without a unit.
  String get _body {
    final InBodyReading r = widget.reading;
    final List<String> lines = <String>[
      'قراءة إن بودي · ${fullDate(r.at)}',
      for (final InBodyField f in r.present)
        '${f.label}: ${_plain(r.of(f)!)}'
            '${f.unit.isEmpty ? '' : ' ${f.unit}'}',
    ];
    return lines.join('\n');
  }

  static String _plain(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  Future<void> _send(List<ChatThread> threads) async {
    if (_sending) {
      return;
    }
    final List<ChatThread> chosen = threads
        .where((ChatThread t) => _choice.providerIds.contains(t.providerId))
        .toList();
    if (chosen.isEmpty) {
      return;
    }
    setState(() {
      _sending = true;
      _error = '';
      _sent = 0;
    });
    int sent = 0;
    for (final ChatThread thread in chosen) {
      try {
        await widget.api
            .sendChatMessage(threadId: thread.id, body: _body);
        sent++;
      } on Exception catch (e) {
        if (mounted) {
          setState(() => _error = '$e');
        }
        break;
      }
    }
    // "Every reading" is his standing answer, so it is kept; "just this one"
    // is exactly that and is not turned into a standing choice behind his back.
    if (_choice.cadence == InBodyCadence.onDemand) {
      await widget.api.inBodyShareSave(widget.memberId, _choice);
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _sending = false;
      _sent = sent;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<List<ChatThread>>(
          future: _threads,
          builder:
              (BuildContext context, AsyncSnapshot<List<ChatThread>> snap) {
            final List<ChatThread> threads = snap.data ?? const <ChatThread>[];
            final bool any = _choice.providerIds.isNotEmpty;
            return ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.lg,
                0,
                AppSpace.lg,
                AppSpace.lg,
              ),
              children: <Widget>[
                const ScreenHeader(
                  title: 'ابعت القراءة لمين؟',
                  subtitle: 'إنت اللي بتختار، ومفيش حاجة بتتبعت لوحدها',
                  premium: true,
                ),
                const SizedBox(height: AppSpace.md),
                if (threads.isEmpty)
                  SurfaceCard(
                    child: Text(
                      'لسه مفيش مدرب أو أخصائي مرتبط بحسابك، فمفيش حد تبعتهوله. '
                      'القراءة محفوظة عندك.',
                      key: const Key('inbody-send-no-threads'),
                      style: AppText.body(t, size: 12.5),
                    ),
                  )
                else ...<Widget>[
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('اللي هتوصله القراءة',
                            style: AppText.title(t, size: 14)),
                        const SizedBox(height: 4),
                        for (final ChatThread thread in threads)
                          _Recipient(
                            thread: thread,
                            selected:
                                _choice.providerIds.contains(thread.providerId),
                            onTap: () => _toggle(thread.providerId),
                            tokens: t,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('كل قد إيه', style: AppText.title(t, size: 14)),
                        const SizedBox(height: 4),
                        for (final InBodyCadence c in InBodyCadence.values)
                          RadioListTile<InBodyCadence>(
                            key: Key('inbody-cadence-${c.name}'),
                            value: c,
                            groupValue: _choice.cadence,
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            title: Text(c.label,
                                style: AppText.body(t, size: 12.5)),
                            onChanged: (InBodyCadence? picked) {
                              if (picked == null) {
                                return;
                              }
                              setState(() {
                                _choice = InBodyShareChoice(
                                  providerIds: _choice.providerIds,
                                  cadence: picked,
                                );
                              });
                            },
                          ),
                        if (_choice.cadence == InBodyCadence.once)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              'القراية دي بس. مش هتتحفظ كاختيار دايم، ومفيش '
                              'حاجة بتتبعت لوحدها في أي حال.',
                              key: const Key('inbody-cadence-note'),
                              style: AppText.caption(t, size: 13),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                  Text(
                    'هتتبعت رسالة فيها أرقام القراءة في المحادثة اللي بينك وبين '
                    'اللي اخترته.',
                    style: AppText.caption(t, size: 13),
                  ),
                  if (_error.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      _error,
                      key: const Key('inbody-send-error'),
                      style: AppText.meta(t, size: 13).copyWith(color: t.danger),
                    ),
                  ],
                  if (_sent > 0) ...<Widget>[
                    const SizedBox(height: AppSpace.sm),
                    Row(
                      children: <Widget>[
                        GymIcon(GymIcons.check, size: 15, color: t.success),
                        const SizedBox(width: 6),
                        Text(
                          'اتبعتت لـ ${countLabel(_sent, 'أشخاص', 'شخص', 'شخصين')}',
                          key: const Key('inbody-send-done'),
                          style: AppText.label(t, size: 12.5),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: AppSpace.md),
                  AppButton(
                    key: const Key('inbody-send'),
                    label: _sending ? 'بنبعت…' : 'ابعت القراءة',
                    onPressed: any && _loaded && !_sending
                        ? () => _send(threads)
                        : null,
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Recipient extends StatelessWidget {
  const _Recipient({
    required this.thread,
    required this.selected,
    required this.onTap,
    required this.tokens,
  });

  final ChatThread thread;
  final bool selected;
  final VoidCallback onTap;
  final AppTokens tokens;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = tokens;
    return InkWell(
      key: Key('inbody-recipient-${thread.providerId}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: <Widget>[
            Icon(
              selected ? Icons.check_box : Icons.check_box_outline_blank,
              size: 20,
              color: selected ? t.action : t.textMuted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(thread.providerName, style: AppText.label(t, size: 13)),
                  Text(
                    thread.providerRole,
                    style: AppText.caption(t, size: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
