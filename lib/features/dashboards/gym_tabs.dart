/// The gym dashboard's tabs, and the permission each one carries.
///
/// The dashboard is not one long page: each function is its own tab, and each
/// tab is a permission the owner grants, so a cashier sees the desk and not the
/// money the gym makes. The same set is used by the staff screen in settings,
/// so a permission cannot exist in one place and be missing in the other.
import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';

enum GymTab {
  home('الرئيسية', 'stats',
      'أرقام النهاردة واللي مستني إجراء. مش فيه تفاصيل حد هنا.'),
  subscriptions('الاشتراكات', 'members',
      'الاشتراكات السارية واللي قربت تخلص. مش فيه تحصيل فلوس.'),
  cashier('الكاشير', 'cashier',
      'اللي مطلوب تحصيله واللي اتحصّل النهاردة وتسليم الوردية. '
      'مش بيغيّر حالة الاشتراك نفسه.'),
  members('الأعضاء', 'members',
      'قايمة الأعضاء وحالة كل واحد. مش فيه فلوس ولا تعديل خطط.'),
  plans('الخطط', 'prices',
      'خطط الجيم وأسعارها وترتيبها للعضو. مش فيه تحصيل.'),
  branches('الفروع', 'branches',
      'كل فرع ببياناته ومواعيده وأجهزته. مش فيه أعضاء.'),
  offers('العروض', 'offers',
      'عروض الجيم وإعلاناته اللي بتظهر على صفحته. مش بتظهر في كاروسيل الرئيسية.'),
  notifications('الإشعارات', 'community',
      'اللي بيتبعت للأعضاء ومين وصله. مش فيه تعديل بياناتهم.'),
  ads('إعلاناتك', 'offers',
      'إعلانات جيمك على صفحته: صورة أو فيديو، ولينك لما حد يدوس. '
      'مش بتظهر في كاروسيل الرئيسية.'),
  search('البحث', 'members',
      'دوّر على عضو بالاسم أو الموبايل. مش فيه تعديل ولا فلوس.'),
  settings('الإعدادات', 'settings',
      'المواعيد والمرافق والصورة والنقاط والتجميد والصلاحيات بتتظبط من هنا، '
      'كل واحدة لوحدها وترجعك زي ما كنت. الفروع والخطط ليهم تاباتهم.');

  const GymTab(this.label, this.permission, this.explanation);

  /// What the tab is called on the strip.
  final String label;

  /// The permission key that shows the tab. The same key the owner grants a
  /// staff member.
  final String permission;

  /// One sentence under the tab header: what this tab is for, and what it
  /// deliberately does not cover.
  final String explanation;
}

/// The tabs a set of granted permissions shows.
///
/// The owner sees every tab; a staff member sees the ones he was granted. An
/// empty set is a closed dashboard, not an open one.
List<GymTab> visibleGymTabs(Set<String> granted, {bool owner = false}) {
  if (owner) {
    return GymTab.values;
  }
  return <GymTab>[
    for (final GymTab tab in GymTab.values)
      if (granted.contains(tab.permission)) tab,
  ];
}

/// The strip of tabs above the dashboard body.
///
/// A horizontal run of pills: the current one is filled, the rest are quiet.
/// It scrolls sideways because eleven tabs do not fit a phone's width, and it
/// scrolls itself to the current tab by arithmetic rather than by measuring
/// where that tab happens to have landed: the widths of the pills before it,
/// added up, are the distance it sits from the start of the strip.
class GymTabStrip extends StatefulWidget {
  const GymTabStrip({
    super.key,
    required this.tabs,
    required this.current,
    required this.onSelect,
  });

  final List<GymTab> tabs;
  final GymTab current;
  final ValueChanged<GymTab> onSelect;

  @override
  State<GymTabStrip> createState() => _GymTabStripState();
}

class _GymTabStripState extends State<GymTabStrip> {
  final ScrollController _scroll = ScrollController();
  final Map<int, GlobalKey> _keys = <int, GlobalKey>{};

  /// Whether the strip has been laid out once. Before that the scroll
  /// controller has no extent to read, so the fade is drawn and then removed
  /// if it turns out the tabs fit.
  bool _laidOut = false;

  /// The gap between pills, from the layout below.
  static const double _gap = 6;
  static const double _edge = AppSpace.lg;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _revealCurrent();
      if (mounted && !_laidOut) {
        setState(() => _laidOut = true);
      }
    });
    // Once more after the first moment: a font that arrives late changes the
    // width of every pill, and a scroll computed against the earlier widths
    // lands short of the tab it was aiming at.
    Future<void>.delayed(const Duration(milliseconds: 350), () {
      if (mounted) {
        _revealCurrent();
      }
    });
  }

  @override
  void didUpdateWidget(GymTabStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.current != widget.current ||
        oldWidget.tabs.length != widget.tabs.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealCurrent());
      Future<void>.delayed(const Duration(milliseconds: 120), () {
        if (mounted) {
          _revealCurrent();
        }
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Where the current pill starts, measured from the strip's leading edge:
  /// the widths of everything before it, plus the gaps, plus the edge padding.
  double? _leadingOfCurrent() {
    double leading = _edge;
    for (int i = 0; i < widget.tabs.length; i++) {
      if (widget.tabs[i] == widget.current) {
        return leading;
      }
      final RenderBox? box =
          _keys[i]?.currentContext?.findRenderObject() as RenderBox?;
      if (box == null) {
        return null;
      }
      leading += box.size.width + _gap;
    }
    return null;
  }

  void _revealCurrent() {
    if (!mounted || !_scroll.hasClients) {
      return;
    }
    final double? leading = _leadingOfCurrent();
    final int at = widget.tabs.indexOf(widget.current);
    final RenderBox? current =
        _keys[at]?.currentContext?.findRenderObject() as RenderBox?;
    if (leading == null || current == null) {
      return;
    }
    final double trailing = leading + current.size.width;
    final double viewport = _scroll.position.viewportDimension;
    final double pixels = _scroll.offset;
    double target = pixels;
    if (leading - _edge < pixels) {
      target = leading - _edge;
    } else if (trailing + _edge > pixels + viewport) {
      target = trailing + _edge - viewport;
    }
    target = target.clamp(0.0, _scroll.position.maxScrollExtent);
    if ((target - pixels).abs() < 0.5) {
      return;
    }
    _scroll.jumpTo(target);
  }

  Widget _pill(AppTokens t, int i) {
    final GymTab tab = widget.tabs[i];
    final bool on = tab == widget.current;
    return Center(
      child: InkWell(
        key: Key('gym-tab-${tab.name}'),
        borderRadius: AppRadius.pillAll,
        onTap: () => widget.onSelect(tab),
        child: Container(
          key: _keys.putIfAbsent(i, () => GlobalKey()),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: on ? t.actionSoft : t.card,
            borderRadius: AppRadius.pillAll,
            border: Border.all(color: on ? t.action : t.border),
          ),
          child: Text(
            tab.label,
            style: AppText.caption(t, size: 13).copyWith(
              color: on ? t.action : t.textMuted,
              fontWeight: on ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  /// How wide the fade at a cut edge is. Wide enough to read as "there is
  /// more", narrow enough that it never eats a word.
  static const double _fade = 28;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    // A tab sliced mid-word at the edge of the strip looks unfinished, and
    // shortening «الاشتراكات» to fit a phone is the wrong fix. A fade at the
    // edge says there is more without lying about what the tab is.
    return SizedBox(
      height: 46,
      child: AnimatedBuilder(
        animation: _scroll,
        builder: (BuildContext context, Widget? _) {
          final bool measured = _scroll.hasClients &&
              _scroll.position.hasContentDimensions;
          final bool fadeStart =
              measured && _scroll.position.extentBefore > 0.5;
          final bool fadeEnd =
              !_laidOut || (measured && _scroll.position.extentAfter > 0.5);
          final Widget strip = SingleChildScrollView(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: _edge),
            child: Row(
              children: <Widget>[
                for (int i = 0; i < widget.tabs.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(width: _gap),
                  _pill(t, i),
                ],
              ],
            ),
          );
          if (!fadeStart && !fadeEnd) {
            return strip;
          }
          final bool rtl = Directionality.of(context) == TextDirection.rtl;
          return ShaderMask(
            key: const Key('gym-tab-strip-fade'),
            blendMode: BlendMode.dstIn,
            shaderCallback: (Rect box) => LinearGradient(
              // The strip runs right to left on an Arabic screen, so the edge
              // that hides content is the right one.
              begin: rtl ? Alignment.centerRight : Alignment.centerLeft,
              end: rtl ? Alignment.centerLeft : Alignment.centerRight,
              colors: <Color>[
                fadeStart ? Colors.transparent : Colors.black,
                Colors.black,
                Colors.black,
                fadeEnd ? Colors.transparent : Colors.black,
              ],
              stops: <double>[
                0,
                (_fade / box.width).clamp(0.0, 0.5),
                (1 - _fade / box.width).clamp(0.5, 1.0),
                1,
              ],
            ).createShader(box),
            child: strip,
          );
        },
      ),
    );
  }
}
