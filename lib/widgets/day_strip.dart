import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// A horizontal strip of day chips that keeps the selected day fully in view.
///
/// Seven day names do not fit a phone, so the strip scrolls. A chip that is
/// half off the edge looks like a bug, not a choice, so the selected day is
/// scrolled to the middle whenever it changes and on first build.
class DayStrip extends StatefulWidget {
  const DayStrip({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelect,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  State<DayStrip> createState() => _DayStripState();
}

class _DayStripState extends State<DayStrip> {
  final List<GlobalKey> _keys = <GlobalKey>[];

  @override
  void initState() {
    super.initState();
    _syncKeys();
    _reveal(widget.selected);
  }

  @override
  void didUpdateWidget(DayStrip old) {
    super.didUpdateWidget(old);
    _syncKeys();
    if (old.selected != widget.selected) {
      _reveal(widget.selected);
    }
  }

  void _syncKeys() {
    while (_keys.length < widget.labels.length) {
      _keys.add(GlobalKey());
    }
  }

  void _reveal(int index) {
    if (index < 0 || index >= widget.labels.length) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BuildContext? chip = _keys[index].currentContext;
      if (chip == null) {
        return;
      }
      Scrollable.ensureVisible(
        chip,
        alignment: 0.5,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        itemCount: widget.labels.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpace.sm),
        itemBuilder: (BuildContext context, int i) => KeyedSubtree(
          key: _keys[i],
          child: _chip(t, widget.labels[i], i == widget.selected, () {
            widget.onSelect(i);
          }),
        ),
      ),
    );
  }

  Widget _chip(AppTokens t, String label, bool selected, VoidCallback onTap) {
    return Material(
      color: selected ? t.action : Colors.transparent,
      shape: StadiumBorder(
        side: BorderSide(color: selected ? t.action : t.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.lg,
            vertical: 9,
          ),
          child: Text(
            label,
            style: AppText.label(t, size: 12.5).copyWith(
              color: selected ? Colors.white : t.text,
            ),
          ),
        ),
      ),
    );
  }
}
