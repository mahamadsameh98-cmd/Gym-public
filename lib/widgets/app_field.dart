import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// The app's text field: a label above, a rounded fill, a hairline that
/// turns emerald on focus, and the error under it in the danger colour.
///
/// One component so a form never falls back to the platform's square input.
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.controller,
    this.label,
    this.hint,
    this.keyboardType,
    this.inputFormatters,
    this.validator,
    this.textCapitalization = TextCapitalization.none,
    this.obscure = false,
    this.prefix,
    this.maxLines = 1,
    this.textDirection,
    this.textAlign,
    this.onChanged,
  });

  final TextEditingController controller;
  final String? label;
  final String? hint;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final String? Function(String?)? validator;
  final TextCapitalization textCapitalization;
  final bool obscure;
  final Widget? prefix;
  final int maxLines;

  /// Set on a field that holds a value read left to right even on an Arabic
  /// screen, such as a phone number: the plus stays in front of the digits
  /// instead of jumping to the end. The label keeps the screen's own
  /// direction, so it still lines up with the labels above and below it.
  final TextDirection? textDirection;
  final TextAlign? textAlign;

  /// Called as the member types, for a field that filters a list live.
  final ValueChanged<String>? onChanged;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  /// A password field starts hidden and the eye inside it reveals it. The eye
  /// always occupies its space, so the text does not jump when it is tapped.
  late bool _hidden = widget.obscure;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final OutlineInputBorder base = OutlineInputBorder(
      borderRadius:
          widget.maxLines == 1 ? AppRadius.pillAll : AppRadius.cardAll,
      borderSide: BorderSide(color: t.border),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (widget.label != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(widget.label!, style: AppText.caption(t, size: 13)),
          ),
        Directionality(
          textDirection: widget.textDirection ?? Directionality.of(context),
          child: TextFormField(
            textAlign: widget.textAlign ?? TextAlign.start,
            controller: widget.controller,
            onChanged: widget.onChanged,
            keyboardType: widget.keyboardType,
            inputFormatters: widget.inputFormatters,
            validator: widget.validator,
            textCapitalization: widget.textCapitalization,
            obscureText: _hidden,
            maxLines: widget.maxLines,
            style: AppText.body(t, size: 15).copyWith(color: t.text),
            cursorColor: t.action,
            decoration: InputDecoration(
              hintText: widget.hint,
              hintStyle: AppText.body(t, size: 14).copyWith(color: t.textFaint),
              prefixIcon: widget.prefix == null
                  ? null
                  : Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: AppSpace.md,
                        end: AppSpace.sm,
                      ),
                      child: widget.prefix,
                    ),
              prefixIconConstraints: const BoxConstraints(minWidth: 0),
              suffixIcon: widget.obscure
                  ? IconButton(
                      onPressed: () => setState(() => _hidden = !_hidden),
                      tooltip: _hidden ? 'إظهار الباسورد' : 'إخفاء الباسورد',
                      icon: Icon(
                        _hidden
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 19,
                        color: t.textMuted,
                      ),
                    )
                  : null,
              suffixIconConstraints: const BoxConstraints(
                minWidth: 44,
                minHeight: 44,
              ),
              filled: true,
              fillColor: t.surface,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpace.lg,
                vertical: 15,
              ),
              border: base,
              enabledBorder: base,
              focusedBorder: base.copyWith(
                borderSide: BorderSide(color: t.action, width: 1.4),
              ),
              errorBorder: base.copyWith(
                borderSide: BorderSide(color: t.danger),
              ),
              focusedErrorBorder: base.copyWith(
                borderSide: BorderSide(color: t.danger, width: 1.4),
              ),
              errorStyle:
                  AppText.caption(t, size: 13).copyWith(color: t.danger),
            ),
          ),
        ),
      ],
    );
  }
}
