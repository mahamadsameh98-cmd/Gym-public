import 'package:flutter/material.dart';

import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/gym_icons.dart';
import 'package:gym_reach/theme/tokens.dart';

/// The button sheet: every pill shape in the new palette, both modes, numbered
/// so one can be picked by number. Preview only.
class ButtonSheet extends StatelessWidget {
  const ButtonSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1A1A1A),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'GymReach — أزرار',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'نفس الترتيب في العمودين. الرقم جنب كل شكل.',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const <Widget>[
                  Expanded(
                    child: TokensScope(
                      tokens: NavyTokens(),
                      child: _Panel(dark: true),
                    ),
                  ),
                  SizedBox(width: 16),
                  Expanded(
                    child: TokensScope(
                      tokens: IvoryTokens(),
                      child: _Panel(dark: false),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.dark});

  final bool dark;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.background,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            dark ? 'الوضع الليلي (navy)' : 'الوضع الفاتح (ivory)',
            style: TextStyle(
              color: t.text,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          _item(t, 1, 'أساسي ممتلئ', _fill(t, 'اشترك', pill: true)),
          _item(t, 2, 'أساسي بسهم', _fill(t, 'اشترك', pill: true, arrow: true)),
          // Gold is an accent, never a control: this row is a mark, not a
          // button shape, and it stays here so the colour can be judged.
          _item(t, 3, 'ذهبي — أكسنت مش زرار', _outline(t, 'مميز', t.accent, t.accentInk)),
          _item(t, 4, 'بحدود خضراء', _outline(t, 'اختار', _emerald(t), _emerald(t))),
          _item(t, 5, 'نص بس (ghost)', _ghost(t)),
          _item(t, 6, 'تدرّج navy→emerald', _gradient(t, 'يلا نبدأ')),
          _item(t, 7, 'زجاج على الهيرو', _glass(t, 'شوف الجيم')),
          _item(t, 8, 'بأيقونة قبل النص', _fill(t, 'تمرين النهاردة', pill: true, icon: GymIcons.dumbbell)),
          _item(t, 9, 'شيب صغير', _chip(t)),
          _item(t, 10, 'زرار البار السفلي', _fill(t, 'كمّل الحجز', pill: true, height: 60)),
          _item(t, 11, 'معطّل (disabled)', _disabled(t)),
          _item(t, 12, 'تحميل (loading)', _loading(t)),
          const SizedBox(height: 6),
          Text(
            'نفس الزرار بتلات أنصاف أقواس',
            style: TextStyle(
              color: t.textFaint,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          _radiiRow(t, filled: true),
          const SizedBox(height: 12),
          _radiiRow(t, filled: false),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              _badge(t, 13),
              const SizedBox(width: 6),
              _badge(t, 14),
              const SizedBox(width: 6),
              _badge(t, 15),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '13 = pill كامل · 14 = 20 · 15 = 16',
                  style: TextStyle(color: t.textFaint, fontSize: 11.5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _item(AppTokens t, int n, String label, Widget pill) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              _badge(t, n),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: t.text,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          pill,
        ],
      ),
    );
  }

  Widget _badge(AppTokens t, int n) {
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: t.card,
        shape: BoxShape.circle,
        border: Border.all(color: t.border),
      ),
      child: Text(
        '$n',
        style: TextStyle(
          color: t.text,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _radiiRow(AppTokens t, {required bool filled}) {
    return Row(
      children: <Widget>[
        Expanded(child: _mini(t, filled ? null : t.accent, 999, filled)),
        const SizedBox(width: 8),
        Expanded(child: _mini(t, filled ? null : t.accent, 20, filled)),
        const SizedBox(width: 8),
        Expanded(child: _mini(t, filled ? null : t.accent, 16, filled)),
      ],
    );
  }

  Widget _mini(AppTokens t, Color? border, double radius, bool filled) {
    return Container(
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled ? t.action : Colors.transparent,
        borderRadius: BorderRadius.circular(radius),
        border: border == null ? null : Border.all(color: border, width: 1.2),
      ),
      child: Text(
        radius >= 999 ? 'pill' : radius.toStringAsFixed(0),
        style: TextStyle(
          color: filled ? t.onAction : t.accentInk,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _shell({
    required AppTokens t,
    required Widget child,
    double radius = 999,
    double height = 52,
    Color? background,
    Color? border,
    Gradient? gradient,
    double borderWidth = 1.2,
  }) {
    return Container(
      height: height,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: background,
        gradient: gradient,
        borderRadius: BorderRadius.circular(radius),
        border: border == null
            ? null
            : Border.all(color: border, width: borderWidth),
      ),
      child: child,
    );
  }

  Widget _label(AppTokens t, String text, Color color, {bool arrow = false}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          text,
          style: TextStyle(
            color: color,
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (arrow) ...<Widget>[
          const SizedBox(width: 6),
          GymIcon(GymIcons.arrow, size: 17, color: color),
        ],
      ],
    );
  }

  Widget _fill(AppTokens t, String text,
      {bool pill = false, bool arrow = false, double height = 52, GymIconData? icon}) {
    return _shell(
      t: t,
      radius: pill ? 999 : 16,
      height: height,
      background: t.action,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            GymIcon(icon, size: 18, color: t.onAction),
            const SizedBox(width: 8),
          ],
          _label(t, text, t.onAction, arrow: arrow),
        ],
      ),
    );
  }

  /// Emerald at text/border weight needs a lighter tint on navy.
  Color _emerald(AppTokens t) =>
      t.isDark ? const Color(0xFF6FD3A8) : t.action;

  Widget _outline(AppTokens t, String text, Color border, Color ink) {
    return _shell(
      t: t,
      border: border,
      child: _label(t, text, ink),
    );
  }

  Widget _ghost(AppTokens t) {
    return _shell(
      t: t,
      background: Colors.transparent,
      child: _label(t, 'شوف التفاصيل', _emerald(t), arrow: true),
    );
  }

  Widget _gradient(AppTokens t, String text) {
    return _shell(
      t: t,
      gradient: AppGradients.hero(t),
      child: _label(t, text, Colors.white, arrow: true),
    );
  }

  Widget _glass(AppTokens t, String text) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: AppGradients.hero(t),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: AppGradients.glass(t),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
        ),
        child: _label(t, text, Colors.white, arrow: true),
      ),
    );
  }

  Widget _chip(AppTokens t) {
    return Row(
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: t.actionSoft,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: t.action.withValues(alpha: 0.5)),
          ),
          child: Text(
            'قريب مني',
            style: TextStyle(
              color: t.action,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: t.card,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: t.border),
          ),
          child: Text(
            'حديث',
            style: TextStyle(
              color: t.textFaint,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _disabled(AppTokens t) {
    return _shell(
      t: t,
      background: t.surface,
      child: _label(t, 'مش متاح', t.textFaint),
    );
  }

  Widget _loading(AppTokens t) {
    return _shell(
      t: t,
      background: t.action,
      child: SizedBox(
        height: 18,
        width: 18,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          valueColor: AlwaysStoppedAnimation<Color>(t.onAction),
        ),
      ),
    );
  }
}
