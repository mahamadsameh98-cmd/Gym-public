import 'dart:async';

import 'package:flutter/material.dart';

import '../../app_version.dart';
import '../../data/api_client.dart';
import '../dashboards/admin_home_screen.dart';
import '../../data/auth/auth_scope.dart';
import '../../data/auth/auth_service.dart';
import '../../data/auth/mock_auth_service.dart';
import '../../models/dashboard.dart';
import '../dashboards/admin_dashboard_screen.dart';
import '../dashboards/gym_dashboard_screen.dart';
import '../dashboards/provider_dashboard_screen.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../widgets/app_button.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/surface_card.dart';
import '../update/update_notice.dart';

import '../training/exercise_library_screen.dart';

/// "الإعدادات": the switches and the plain rows. The theme switch is the one
/// live control; the rest hold their state for this screen only.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.api, this.onToggleTheme});

  final ApiClient api;
  final VoidCallback? onToggleTheme;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  AppRole _role = AppRole.member;

  /// True when the signed-in address is the owner's. The session resolves after
  /// the first frame, so this follows the auth stream rather than reading once.
  bool _isOwner = false;

  /// Who holds the owner role on this device, said in words so he can always
  /// tell which account it is.
  String? _ownerLine;
  StreamSubscription<Session?>? _authSub;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final AuthService auth = AuthScope.of(context);
    if (_authSub != null) {
      return;
    }
    auth.current().then((Session? s) {
      if (mounted) {
        setState(() => _isOwner = s?.isOwner ?? false);
      }
    });
    _loadOwnerLine(auth);
    _authSub = auth.changes.listen((Session? s) {
      if (mounted) {
        setState(() => _isOwner = s?.isOwner ?? false);
      }
    }, onError: (Object _) {
      // Same as حسابي: a dead stream must not take the screen down with it.
    });
  }

  /// Asks before it acts, then clears the session. The dialog names what
  /// happens next, because being thrown to a sign-in screen without warning is
  /// how a member decides the app lost his account.
  Future<void> _confirmSignOut() async {
    final AppTokens t = TokensScope.of(context);
    final bool? sure = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialog) => AlertDialog(
        backgroundColor: t.surface,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.cardAll),
        content: Text(
          'هتخرج من الحساب وترجع لشاشة الدخول. تحب تكمّل؟',
          style: AppText.body(t, size: 14),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text('لا', style: TextStyle(color: t.textMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text('اخرج', style: TextStyle(color: t.danger)),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) {
      return;
    }
    await AuthScope.of(context).signOut();
  }

  Future<void> _loadOwnerLine(AuthService auth) async {
    final Session? owner = await auth.owner();
    if (!mounted || owner == null) {
      return;
    }
    setState(() {
      _ownerLine = owner.isDemoOwner
          ? 'المالك على الجهاز ده لسه حساب النسخة التجريبية: '
              '${owner.email}. أول حساب تعمله بيملك الجهاز.'
          : 'المالك على الجهاز ده: ${owner.name} · ${owner.email}';
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: <Widget>[
            const ScreenHeader(
                title: 'الإعدادات', subtitle: 'التحكم في التطبيق'),
            // The owner's door is the first thing on the screen. It was at the
            // bottom, under "عن التطبيق", and the owner scrolled past it and
            // reported that it did not exist.
            _ownerCard(t),
            const SectionHeader(title: 'الإشعارات'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: SurfaceCard(
                  child: Text(
                'افتح الجرس عشان تشوف الجديد. الإشعارات دلوقتي جوه التطبيق وعلى الجهاز ده بس.',
                style: AppText.body(t),
              )),
            ),
            const SectionHeader(title: 'المظهر'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: SurfaceCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: <Widget>[
                    _switchRow(
                      t,
                      label: 'الوضع الليلي',
                      value: t.isDark,
                      onChanged: (_) => widget.onToggleTheme?.call(),
                    ),
                    _divider(t),
                    _plainRow(t, 'اللغة', 'العربية'),
                    _divider(t),
                    _plainRow(t, 'العملة', 'جنيه مصري'),
                  ],
                ),
              ),
            ),
            const SectionHeader(title: 'عن التطبيق'),
            const UpdateNotice(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: SurfaceCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: <Widget>[
                    _plainRow(t, 'الشروط والأحكام', ''),
                    _divider(t),
                    _plainRow(t, 'سياسة الخصوصية', ''),
                    _divider(t),
                    _plainRow(t, 'النسخة', appVersion),
                    _divider(t),
                    InkWell(
                      borderRadius: AppRadius.pillAll,
                      onTap: () =>
                          Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => const ExerciseCreditsScreen(),
                      )),
                      child:
                          _plainRow(t, 'المصادر والتراخيص', 'مكتبة التمارين'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpace.lg),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: _roleCard(t),
            ),
            const SizedBox(height: AppSpace.lg),
            // Signing out is its own act, not a link at the bottom of a list:
            // it says what it does, asks first, and then clears the session so
            // the next launch starts signed out.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('الحساب', style: AppText.label(t, size: 14)),
                    const SizedBox(height: 4),
                    Text(
                      'لو خرجت، هترجع لشاشة الدخول وتدخل تاني بنفس الإيميل '
                      'والباسورد. بياناتك بتفضل زي ما هي.',
                      style: AppText.caption(t, size: 13),
                    ),
                    const SizedBox(height: AppSpace.md),
                    AppButton(
                      label: 'تسجيل خروج',
                      tone: AppButtonTone.destructive,
                      arrow: false,
                      onPressed: _confirmSignOut,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpace.xxl),
          ],
        ),
      ),
    );
  }

  /// A pill switch drawn by hand: the Material switch inverts its colours
  /// between modes on web, and the shape is part of the identity here.
  Widget _pillSwitch(
    AppTokens t, {
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: AppMotion.fast,
        curve: AppMotion.curve,
        width: 46,
        height: 28,
        padding: const EdgeInsets.all(3),
        alignment: value ? Alignment.centerLeft : Alignment.centerRight,
        decoration: BoxDecoration(
          color: value ? t.action : t.surface,
          borderRadius: AppRadius.pillAll,
          border: Border.all(
            color: value ? t.action : t.borderStrong,
            width: 1,
          ),
        ),
        child: Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: value ? Colors.white : t.textFaint,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }

  Widget _divider(AppTokens t) =>
      Divider(height: 1, thickness: 1, color: t.border);

  Widget _switchRow(
    AppTokens t, {
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.lg,
        vertical: 6,
      ),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label, style: AppText.label(t, size: 14))),
          _pillSwitch(t, value: value, onChanged: onChanged),
        ],
      ),
    );
  }

  Widget _plainRow(AppTokens t, String label, String meta) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.lg,
        vertical: AppSpace.md,
      ),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label, style: AppText.label(t, size: 14))),
          Text(meta, style: AppText.caption(t, size: 13)),
          const SizedBox(width: 6),
          Icon(Icons.chevron_left, size: 18, color: t.textFaint),
        ],
      ),
    );
  }
}

extension _RoleCard on _SettingsScreenState {
  /// The review tool: swap which side of the product is on screen. It sits in
  /// settings on purpose and never appears on the sign-up screen.
  /// The owner's own door. It is not the demo role switch: it is there because
  /// the signed-in address is the owner's, so he never has to pick a role to
  /// reach the admin panel.
  Widget _ownerCard(AppTokens t) {
    if (!_isOwner) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        0,
        AppSpace.lg,
        AppSpace.md,
      ),
      child: SurfaceCard(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (BuildContext _) => AdminHomeScreen(api: widget.api),
          ),
        ),
        child: Row(
          children: <Widget>[
            // The same quiet mark the rows under it use: this is a door, not a
            // status badge.
            Icon(Icons.shield_outlined, size: 20, color: t.textMuted),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('لوحة الإدارة', style: AppText.label(t, size: 14)),
                  const SizedBox(height: 2),
                  Text(
                    'حساب المالك · كل حاجة مفتوحة',
                    style: AppText.meta(t, size: 13),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_left, size: 18, color: t.textFaint),
          ],
        ),
      ),
    );
  }

  Widget _roleCard(AppTokens t) {
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('وضع المراجعة', style: AppText.h2(t, size: 17)),
          const SizedBox(height: 4),
          Text(
            'بتشوف التطبيق بعين مين. ده أداة تجربة، مش جزء من التسجيل.',
            style: AppText.caption(t, size: 13),
          ),
          const SizedBox(height: 4),
          Text(
            _ownerLine ?? 'لوحة الإدارة بتتفتح بحساب المالك.',
            style: AppText.caption(t, size: 13),
          ),
          const SizedBox(height: AppSpace.md),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final AppRole r in AppRole.values)
                GestureDetector(
                  onTap: () => setState(() => _role = r),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: _role == r ? t.action : t.surfaceAlt,
                      borderRadius: AppRadius.pillAll,
                      border: Border.all(
                        color: _role == r ? t.action : t.border,
                      ),
                    ),
                    child: Text(
                      r.label,
                      style: TextStyle(
                        color: _role == r ? t.onAction : t.text,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (_role.hasDashboard) ...<Widget>[
            const SizedBox(height: AppSpace.md),
            if (_role == AppRole.gymOwner)
              AppButton(
                label: 'افتح لوحة الجيم',
                height: 44,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (BuildContext _) =>
                        GymDashboardScreen(api: widget.api),
                  ),
                ),
              )
            else if (_role == AppRole.coach || _role == AppRole.nutritionist)
              AppButton(
                label: 'افتح لوحة ${_role.label}',
                height: 44,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (BuildContext _) => ProviderDashboardScreen(
                      api: widget.api,
                      providerId: _role == AppRole.coach ? 'c-ahmed' : 'n-sara',
                    ),
                  ),
                ),
              )
            else
              AppButton(
                label: 'افتح لوحة الإدارة',
                height: 44,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (BuildContext _) =>
                        AdminHomeScreen(api: widget.api),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
