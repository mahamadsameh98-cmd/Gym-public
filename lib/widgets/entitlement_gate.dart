import 'package:flutter/material.dart';

import '../data/api_client.dart';
import '../data/demo_flags.dart';
import '../data/entitlements/entitlements.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'app_button.dart';
import 'premium_badge.dart';
import 'screen_header.dart';
import 'surface_card.dart';

/// Asks the data layer whether this member may open [feature], and either shows
/// the screen or says what premium adds.
///
/// A screen is never hidden for lack of a grant: it asks here and is refused,
/// so the same screen can be free today and premium tomorrow without a change
/// in the screen itself.
class EntitlementGate extends StatefulWidget {
  const EntitlementGate({
    super.key,
    required this.api,
    required this.feature,
    required this.builder,
    this.onUnlock,
    this.title,
    this.subtitle,
    this.enforce = false,
  });

  final ApiClient api;
  final Feature feature;

  /// The screen itself, built only when the member may open it.
  final WidgetBuilder builder;

  /// The screen's own header, so a locked screen still says where the member is
  /// instead of looking like a missing screen.
  final String? title;
  final String? subtitle;

  /// Ask for the grant even while the rest of the app is still free.
  ///
  /// The premium layer is off by default in this build, so every other gate
  /// opens. A rule the owner has stated for one screen only (subscribing to a
  /// gym needs premium) is enforced here without turning the whole layer on.
  final bool enforce;

  /// What the "افتح الخطة المدفوعة" action does. In this build it activates the grant
  /// on the mock; once the gateway is chosen it starts the purchase.
  final Future<void> Function()? onUnlock;

  @override
  State<EntitlementGate> createState() => _EntitlementGateState();
}

class _EntitlementGateState extends State<EntitlementGate> {
  Entitlements? _entitlements;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final Entitlements e = await widget.api.entitlements();
    if (!mounted) {
      return;
    }
    setState(() => _entitlements = e);
  }

  Future<void> _unlock() async {
    setState(() => _busy = true);
    await _unlockAction();
    await _load();
    if (mounted) {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Premium is switched off in this build. The screen opens, and nothing on
    // it asks for a subscription: no gate is reachable at all.
    if (!premiumGatesOn && !widget.enforce) {
      return widget.builder(context);
    }
    final AppTokens t = TokensScope.of(context);
    final Entitlements? e = _entitlements;
    if (e == null) {
      return Center(child: CircularProgressIndicator(color: t.action));
    }
    final bool allowed =
        widget.enforce ? e.allowsEnforced(widget.feature) : e.allows(widget.feature);
    if (allowed) {
      return widget.builder(context);
    }
    return _locked(t);
  }

  /// The action the locked card offers. A screen can override it, but every
  /// locked screen has one: a locked screen with no way forward is a dead end.
  Future<void> Function() get _unlockAction =>
      widget.onUnlock ?? () => widget.api.activateGrant(Grant.premium);

  Widget _locked(AppTokens t) {
    // A locked screen keeps the app's surface, so it reads as the same screen
    // with a line drawn across it, not as a different, broken page.
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: _lockedBody(t),
      ),
    );
  }

  Widget _lockedBody(AppTokens t) {
    return ListView(
      padding: EdgeInsets.zero,
      children: <Widget>[
        ScreenHeader(
          title: widget.title ?? widget.feature.label,
          subtitle: widget.subtitle ?? 'من طبقة المتابعة',
          trailing: const PremiumBadge(),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.lg,
            AppSpace.sm,
            AppSpace.lg,
            AppSpace.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _card(t),
              const SizedBox(height: AppSpace.md),
              AppButton(
                label: 'افتح الخطة المدفوعة',
                busy: _busy,
                onPressed: _busy ? null : _unlock,
              ),
              const SizedBox(height: AppSpace.sm),
              Text(
                'الاشتراك بيتجدد شهرياً، وتقدر تلغيه في أي وقت.',
                style: AppText.meta(t, size: 13),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _card(AppTokens t) {
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('إيه اللي جوه الخطة المدفوعة', style: AppText.h2(t, size: 17)),
          const SizedBox(height: AppSpace.sm),
          Text(
            'الحاجات دي كلها بتيجي مع الخطة المدفوعة، '
            'والجيمات والعروض والدخول مفتوحين من غير اشتراك.',
            style: AppText.body(t, size: 13),
          ),
          const SizedBox(height: AppSpace.md),
          Text(
            <String>[
              for (final Feature f in Entitlements.lockedWhenFree)
                '•\u2009${f.label}',
            ].join('\n'),
            style: AppText.meta(t, size: 13).copyWith(height: 1.9),
          ),
        ],
      ),
    );
  }
}
