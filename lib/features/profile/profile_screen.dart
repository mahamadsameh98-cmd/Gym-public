import 'package:flutter/material.dart';

import '../../data/api_client.dart';
import '../../data/demo_flags.dart';
import '../../data/entitlements/entitlements.dart';
import '../../models/gym.dart';
import '../../models/member.dart';
import '../../theme/app_theme.dart';
import '../../util/format.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../widgets/screen_header.dart';
import '../../widgets/stat_tile.dart';
import '../../widgets/surface_card.dart';
import '../subscription/subscription_screen.dart';

/// "بروفايلي": who the member is, their numbers, and the way into settings and
/// the subscription. Reading only; every change happens on its own screen.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.api, this.onToggleTheme});

  final ApiClient api;
  final VoidCallback? onToggleTheme;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late Future<_ProfileData> _data = _load();

  /// The rows print names, never keys: the gym's own name for the home gym and
  /// the member's plan in Arabic, so no raw id or Latin tier name reaches the
  /// screen.
  Future<_ProfileData> _load() async {
    final Member m = await widget.api.currentMember();
    final Gym? gym =
        m.homeGymId.isEmpty ? null : await widget.api.gym(m.homeGymId);
    final Entitlements e = await widget.api.entitlements();
    return _ProfileData(member: m, gym: gym, premium: e.isPremium);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<_ProfileData>(
          future: _data,
          builder: (BuildContext context, AsyncSnapshot<_ProfileData> snap) {
            final _ProfileData? data = snap.data;
            if (data == null) {
              return Center(child: CircularProgressIndicator(color: t.action));
            }
            final Member m = data.member;
            return ListView(
              padding: EdgeInsets.zero,
              children: <Widget>[
                const ScreenHeader(title: 'بروفايلي', subtitle: 'بياناتك'),
                _identity(t, m),
                const SectionHeader(title: 'أرقامك'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: StatTile(
                          icon: GymIcons.check,
                          value: '${m.visitsThisMonth}',
                          label: 'زيارة الشهر ده',
                        ),
                      ),
                      const SizedBox(width: AppSpace.md),
                      Expanded(
                        child: StatTile(
                          icon: GymIcons.star,
                          value: m.memberCode.split('-').last,
                          label: 'رقم العضوية',
                        ),
                      ),
                    ],
                  ),
                ),
                const SectionHeader(title: 'الحساب'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                  child: SurfaceCard(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: <Widget>[
                        // With premium switched off there is nothing to
                        // subscribe to, so the row that sells it is not here:
                        // no price, no prompt, nothing to tap.
                        if (premiumGatesOn) ...<Widget>[
                          _row(
                            t,
                            icon: GymIcons.star,
                            label: 'الاشتراك والخطة',
                            meta: data.premium
                                ? 'الخطة المدفوعة'
                                : 'الخطة المجانية',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (BuildContext context) =>
                                    SubscriptionScreen(api: widget.api),
                              ),
                            ),
                          ),
                          _divider(t),
                        ],
                        _row(
                          t,
                          icon: GymIcons.capsule,
                          label: 'طرق الدفع',
                          // No card is on file and nothing in this build moves
                          // money, so the row says what it is. A number that
                          // reads as "my card is saved" is worse than no row.
                          meta: 'مفيش طريقة دفع محفوظة',
                        ),
                        // No settings row: everything it held is a row of its
                        // own on «حسابي» (the appearance switch above all), so
                        // it led to a screen that repeated the list it sat in.
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.xxl),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _identity(AppTokens t, Member m) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
      padding: const EdgeInsets.all(AppSpace.xl),
      decoration: BoxDecoration(
        gradient: AppGradients.hero(t),
        borderRadius: AppRadius.cardAll,
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 62,
            height: 62,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              shape: BoxShape.circle,
              border: Border.all(
                color: t.accent.withValues(alpha: 0.65),
                width: 1.4,
              ),
            ),
            child: Text(
              m.firstName.characters.first,
              style: AppText.h1(t, size: 24).copyWith(color: Colors.white),
            ),
          ),
          const SizedBox(width: AppSpace.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  m.name,
                  style: AppText.h2(t, size: 19).copyWith(color: Colors.white),
                ),
                const SizedBox(height: 4),
                Text(
                  m.phone.isEmpty ? ltr(m.memberCode) : ltr(m.phone),
                  // A phone number is LTR even inside an RTL layout, or the
                  // leading + lands at the end.
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.right,
                  style: AppText.caption(t, size: 13).copyWith(
                    color: t.onBannerMuted,
                  ),
                ),
                const SizedBox(height: AppSpace.sm),
                Text(
                  'عضو معانا من ${m.joinedAt.year}',
                  style: AppText.caption(t, size: 13).copyWith(
                    color: t.accent,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider(AppTokens t) =>
      Divider(height: 1, thickness: 1, color: t.border);

  Widget _row(
    AppTokens t, {
    required GymIconData icon,
    required String label,
    String? meta,
    VoidCallback? onTap,
  }) {
    // No destination, no chevron: a row that looks like a door and opens
    // nothing is worse than a row that reads as a value.
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.lg,
          vertical: AppSpace.md,
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: t.actionSoft,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Center(
                child: GymIcon(icon, size: 17, color: t.action),
              ),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(child: Text(label, style: AppText.label(t, size: 14))),
            if (meta != null) ...<Widget>[
              Text(meta, style: AppText.caption(t, size: 13)),
              const SizedBox(width: 6),
            ],
            if (onTap != null)
              Icon(Icons.chevron_left, size: 18, color: t.textFaint),
          ],
        ),
      ),
    );
  }
}

/// What the profile rows need, loaded once: the member, his home gym as a name,
/// and whether he is on the paid plan.
class _ProfileData {
  const _ProfileData({
    required this.member,
    required this.gym,
    required this.premium,
  });

  final Member member;
  final Gym? gym;
  final bool premium;
}
