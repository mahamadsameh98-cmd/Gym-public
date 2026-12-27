// Editing a page where it is written.
//
// The provider's page is the editing surface: a small pencil beside each thing
// he owns, and tapping it turns that one line into a field in place. No form on
// another screen, because the thing being edited has to stay visible while it
// is being edited — that is what makes it obvious which element a change will
// land on.
//
// One widget, used by the gym, the coach and the nutritionist. The differences
// between them are the labels and what the save does, never the mechanics.

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/gym_icons.dart';
import '../theme/tokens.dart';

/// A line of text with its own pencil, editable in place.
class InlineEdit extends StatefulWidget {
  const InlineEdit({
    super.key,
    required this.value,
    required this.onSave,
    this.enabled = false,
    this.multiline = false,
    this.maxLines = 1,
    this.textStyle,
    this.emptyHint = '',
    this.label = '',
    this.fieldKey,
    this.pencilKey,
    this.placeholderStyle,
  });

  /// What the line says now. Empty is a real state: the page then shows
  /// [emptyHint] rather than a blank gap, so the owner can see what to write.
  final String value;

  /// Saves the new words. Throwing leaves the field open with the error under
  /// it, so a failed save never looks like a successful one.
  final Future<void> Function(String value) onSave;

  /// False for a member, or for an element the provider has no grant on.
  final bool enabled;

  final bool multiline;
  final int maxLines;

  /// The style the line is set in, so the field it becomes looks like the same
  /// line rather than a form control dropped onto the page.
  final TextStyle? textStyle;

  final String emptyHint;
  final String label;

  final Key? fieldKey;
  final Key? pencilKey;
  final TextStyle? placeholderStyle;

  @override
  State<InlineEdit> createState() => _InlineEditState();
}

class _InlineEditState extends State<InlineEdit> {
  bool _editing = false;
  bool _busy = false;
  String _error = '';
  late final TextEditingController _controller =
      TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(InlineEdit old) {
    super.didUpdateWidget(old);
    // A save from somewhere else (a reload after a photo change, say) replaces
    // the words on the page; the field follows unless it is being typed in.
    if (!_editing && old.value != widget.value) {
      _controller.text = widget.value;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _start() {
    setState(() {
      _editing = true;
      _error = '';
      _controller.text = widget.value;
    });
  }

  void _cancel() {
    setState(() {
      _editing = false;
      _error = '';
    });
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      await widget.onSave(_controller.text.trim());
      if (!mounted) {
        return;
      }
      setState(() {
        _editing = false;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _error = 'متحفظش. جرّب تاني.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final TextStyle style = widget.textStyle ?? AppText.body(t, size: 13);
    if (_editing) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          TextField(
            key: widget.fieldKey,
            controller: _controller,
            autofocus: true,
            enabled: !_busy,
            minLines: 1,
            maxLines: widget.multiline ? widget.maxLines : 1,
            textInputAction:
                widget.multiline ? TextInputAction.newline : TextInputAction.done,
            onSubmitted: widget.multiline ? null : (_) => _save(),
            style: style.copyWith(color: t.text),
            decoration: InputDecoration(
              isDense: true,
              labelText: widget.label.isEmpty ? null : widget.label,
              filled: true,
              fillColor: t.surfaceAlt,
              border: OutlineInputBorder(
                borderRadius: AppRadius.cardAll,
                borderSide: BorderSide(color: t.borderStrong),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              TextButton(
                key: const Key('inline-save'),
                onPressed: _busy ? null : _save,
                child: Text('حفظ', style: AppText.label(t, size: 13)),
              ),
              TextButton(
                key: const Key('inline-cancel'),
                onPressed: _busy ? null : _cancel,
                child: Text('إلغاء',
                    style: AppText.label(t, size: 13)
                        .copyWith(color: t.textMuted)),
              ),
              if (_error.isNotEmpty)
                Expanded(
                  child: Text(
                    _error,
                    key: const Key('inline-error'),
                    style: AppText.meta(t, size: 13).copyWith(color: t.danger),
                  ),
                ),
            ],
          ),
        ],
      );
    }

    final bool empty = widget.value.trim().isEmpty;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Flexible(
          child: Text(
            empty ? widget.emptyHint : widget.value,
            style: empty
                ? (widget.placeholderStyle ??
                    style.copyWith(color: t.textMuted))
                : style,
          ),
        ),
        if (widget.enabled) ...<Widget>[
          const SizedBox(width: 6),
          Semantics(
            button: true,
            label: widget.label.isEmpty ? 'عدّل' : 'عدّل ${widget.label}',
            child: InkWell(
              key: widget.pencilKey,
              onTap: _start,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: GymIcon(GymIcons.edit, size: 15, color: t.textMuted),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
