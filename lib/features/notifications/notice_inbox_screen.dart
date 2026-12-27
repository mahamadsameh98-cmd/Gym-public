import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/api_client.dart';
import '../../models/app_notice.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../gym_profile/gym_profile_screen.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/tag.dart';

class NoticeBell extends StatefulWidget {
  const NoticeBell(
      {super.key, required this.api, required this.scope, this.onHero = false});
  final ApiClient api;
  final NoticeScope scope;
  final bool onHero;

  @override
  State<NoticeBell> createState() => _NoticeBellState();
}

class _NoticeBellState extends State<NoticeBell> {
  late Future<List<AppNotice>> _list = widget.api.notices(widget.scope);
  StreamSubscription<String>? _changes;

  /// The notices that were already in the inbox the last time the bell looked.
  /// Null until the first read lands, so opening the screen never chimes for
  /// notifications that were sitting there before it opened.
  Set<String>? _knownIds;

  @override
  void initState() {
    super.initState();
    _remember();
    _watch();
  }

  void _remember() {
    _list.then((List<AppNotice> list) {
      _knownIds ??= list.map((AppNotice n) => n.id).toSet();
    });
  }

  /// A cue for a notice that arrived while the app is open.
  ///
  /// The platform's own alert sound is used on purpose: it is the shortest cue
  /// there is and it obeys the phone's sound settings, so a phone on silent or
  /// vibrate stays silent. Nothing here raises the volume, and a notice that
  /// was already in the inbox makes no sound at all.
  void _cue() {
    SystemSound.play(SystemSoundType.alert);
  }

  void _watch() {
    _changes?.cancel();
    _changes = widget.api.noticeChanges.listen((key) async {
      if (!mounted || key != widget.scope.key) return;
      final List<AppNotice> next = await widget.api.notices(widget.scope);
      if (!mounted) return;
      final Set<String> ids = next.map((AppNotice n) => n.id).toSet();
      final Set<String>? known = _knownIds;
      final bool arrived = known != null && ids.difference(known).isNotEmpty;
      _knownIds = ids;
      if (arrived) _cue();
      setState(() {
        _list = Future<List<AppNotice>>.value(next);
      });
    });
  }

  @override
  void dispose() {
    _changes?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant NoticeBell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scope.key != widget.scope.key ||
        oldWidget.api != widget.api) {
      _list = widget.api.notices(widget.scope);
      // A different inbox starts with a clean slate: nothing in it counts as
      // newly arrived.
      _knownIds = null;
      _remember();
      _watch();
    }
  }

  Future<void> _open() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) =>
            NoticeInboxScreen(api: widget.api, scope: widget.scope)));
    if (mounted)
      setState(() {
        _list = widget.api.notices(widget.scope);
      });
  }

  @override
  Widget build(BuildContext context) {
    final t = TokensScope.of(context);
    return FutureBuilder<List<AppNotice>>(
        future: _list,
        builder: (context, snap) {
          final unread = snap.data?.any((n) => !n.read) ?? false;
          return Tooltip(
              message: unread ? 'فيه إشعارات جديدة' : 'الإشعارات',
              child: Material(
                color: widget.onHero
                    ? Colors.white.withValues(alpha: 0.10)
                    : t.surface,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                    onTap: _open,
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child:
                          Stack(alignment: Alignment.center, children: <Widget>[
                        GymIcon(GymIcons.bell,
                            size: 20,
                            color: widget.onHero ? Colors.white : t.text),
                        if (unread)
                          PositionedDirectional(
                              top: 7,
                              end: 7,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                    color: t.accent, shape: BoxShape.circle),
                                child: const SizedBox(width: 7, height: 7),
                              )),
                      ]),
                    )),
              ));
        });
  }
}

class NoticeInboxScreen extends StatefulWidget {
  const NoticeInboxScreen({super.key, required this.api, required this.scope});
  final ApiClient api;
  final NoticeScope scope;

  @override
  State<NoticeInboxScreen> createState() => _NoticeInboxScreenState();
}

class _NoticeInboxScreenState extends State<NoticeInboxScreen> {
  late Future<List<AppNotice>> _list = widget.api.notices(widget.scope);
  StreamSubscription<String>? _changes;

  @override
  void initState() {
    super.initState();
    _watch();
  }

  void _watch() {
    _changes?.cancel();
    _changes = widget.api.noticeChanges.listen((key) {
      if (mounted && key == widget.scope.key)
        setState(() {
          _list = widget.api.notices(widget.scope);
        });
    });
  }

  @override
  void dispose() {
    _changes?.cancel();
    super.dispose();
  }

  void _refresh() => setState(() {
        _list = widget.api.notices(widget.scope);
      });

  Future<void> _read(AppNotice notice) async {
    try {
      await widget.api.markNoticeRead(widget.scope, notice.id);
      if (mounted) _refresh();
    } on Exception {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('مقدرناش نعلّم عليه كمقروء. جرّب تاني.')));
    }
  }

  /// A notice is read by opening it. When it is about a gym, it opens that
  /// gym, where the offer it names is priced into the plans.
  Future<void> _openNotice(AppNotice notice) async {
    if (!notice.read) {
      await _read(notice);
    }
    final String? gymId = notice.gymId;
    if (gymId == null || !mounted) {
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => GymProfileScreen(api: widget.api, gymId: gymId),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final t = TokensScope.of(context);
    return Scaffold(
        backgroundColor: t.background,
        body: SafeArea(
            child: FutureBuilder<List<AppNotice>>(
          future: _list,
          builder: (context, snap) {
            final notices = snap.data;
            return ListView(children: <Widget>[
              const ScreenHeader(
                  title: 'الإشعارات',
                  subtitle: 'جوه التطبيق وعلى الجهاز ده بس'),
              if (snap.hasError)
                Padding(
                    padding: const EdgeInsets.all(16),
                    child: AppButton(label: 'جرّب تاني', onPressed: _refresh))
              else if (notices == null)
                Center(child: CircularProgressIndicator(color: t.action))
              else if (notices.isEmpty)
                Padding(
                    padding: const EdgeInsets.all(16),
                    child: SurfaceCard(
                        child: Text(
                            'مفيش إشعارات لسه. لو حصل تغيير يخصك هيظهر هنا.',
                            style: AppText.body(t))))
              else
                for (final notice in notices)
                  Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: SurfaceCard(
                        onTap: () => _openNotice(notice),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(children: <Widget>[
                                Expanded(
                                    child: Text(notice.title,
                                        style: AppText.h2(t, size: 16))),
                                if (!notice.read)
                                  const Tag(
                                      label: 'جديد', tone: TagTone.action),
                              ]),
                              const SizedBox(height: 5),
                              Text(notice.body, style: AppText.body(t)),
                              const SizedBox(height: 8),
                              Text(
                                  '${fullDate(notice.at.toLocal())} · ${clockTime(notice.at.toLocal())}',
                                  style: AppText.meta(t, size: 13)),
                            ]),
                      )),
            ]);
          },
        )));
  }
}
