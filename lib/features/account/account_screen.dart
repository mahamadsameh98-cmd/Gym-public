import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/ledger/provider_links_repository.dart';
import 'provider_requests_screen.dart';
import 'package:flutter/services.dart';

import '../../app_version.dart';
import '../../data/api_client.dart';
import '../../data/inbody/last_read_store.dart';
import '../../data/auth/auth_scope.dart';
import '../../data/auth/auth_service.dart';
import '../../data/demo_flags.dart';
import '../../data/profile_photo.dart';
import '../../data/referral_store.dart';
import '../../models/app_notice.dart';
import '../../models/member.dart';
import '../../theme/app_theme.dart';
import '../../theme/gym_icons.dart';
import '../../theme/tokens.dart';
import '../../util/format.dart';
import '../../widgets/avatar.dart';
import '../community/community_screen.dart';
import '../dashboards/admin_home_screen.dart';
import '../dashboards/provider_application_screen.dart';
import 'my_points_screen.dart';
import '../../data/ledger/member_ledger_repository.dart';
import '../../data/ledger/membership_requests_repository.dart';
import '../membership_card/membership_card_screen.dart';
import '../notifications/notice_inbox_screen.dart';
import '../referrals/referral_screen.dart';
import '../auth/password_reset_screen.dart';
import '../subscription/subscription_screen.dart';
import '../training/exercise_library_screen.dart';
import 'appearance_screen.dart';
import 'edit_profile_screen.dart';
import 'owner_code_screen.dart';
import 'profile_photo_screen.dart';

/// "حسابي": the member's own page, as a list of what he can do.
///
/// One row per function, a line icon beside the label, a hairline between rows,
/// and nothing else: no cards, no group headers, no explanation under a row. A
/// row exists only when there is a screen behind it, and every row opens one
/// small screen and comes back here. The share block at the bottom is the one
/// place with more than a row, because a link needs room to be read and copied.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, required this.api, this.onToggleTheme});

  final ApiClient api;
  final VoidCallback? onToggleTheme;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  late Future<Member> _member = widget.api.currentMember();

  /// The member's shareable link, built from the invite code the app already
  /// keeps for him. Null until it is read, and null when it cannot be read.
  Future<Uri?>? _link;

  bool _isOwner = false;

  /// Whether this account may open the platform's screens: the device owner
  /// record, or the super-admin role the database holds for it. The door asked
  /// only the first of those, which is why an account given the role saw an
  /// ordinary «حسابي» with no door on it at all.
  bool _isPlatformAdmin = false;
  StreamSubscription<Session?>? _authSub;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final AuthService auth = AuthScope.of(context);
    if (_authSub != null) {
      return;
    }
    _link ??= _readLink();
    auth.current().then((Session? s) {
      if (mounted) {
        setState(() {
          _isOwner = s?.isOwner ?? false;
          _isPlatformAdmin = s?.isPlatformAdmin ?? false;
        });
      }
    });
    _authSub = auth.changes.listen((Session? s) {
      if (mounted) {
        setState(() {
          _isOwner = s?.isOwner ?? false;
          _isPlatformAdmin = s?.isPlatformAdmin ?? false;
        });
      }
    }, onError: (Object _) {
      // A stream that errors is a stream that stops. The page keeps whatever it
      // already knew rather than failing to build: the owner rows are a
      // courtesy here, not a permission.
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  Future<Uri?> _readLink() async {
    final Session? session = await AuthScope.of(context).current();
    if (session == null) {
      return null;
    }
    final String code = await ReferralStore().codeFor(session.email);
    return ReferralStore.link(code);
  }

  Future<void> _refresh() async {
    setState(() {
      _member = widget.api.currentMember();
      _link = _readLink();
    });
  }

  /// Opens the requests waiting on this member's own code. The code comes from
  /// the same place the account shows it, so the hash matches what a gym wrote.
  Future<void> _openProviderRequests() async {
    final Session? session = await AuthScope.of(context).current();
    if (session == null || !mounted) {
      return;
    }
    final String code = await ReferralStore().codeFor(session.email);
    if (!mounted) {
      return;
    }
    await _open(ProviderRequestsScreen(
      // For a Firebase account the session's memberId is the auth uid; the
      // confirmation writes exactly that.
      uid: session.memberId,
      name: session.name,
      code: code,
      links: ProviderLinksRepository(),
    ));
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (BuildContext _) => screen),
    );
    // A row that changes something (the name, the photo, the theme) has to be
    // reflected here when he comes back.
    if (mounted) {
      await _refresh();
    }
  }

  /// What the camera read last, shown as it came out.
  Future<void> _showLastRead(AppTokens t) async {
    final String? text = await const LastReadStore().read();
    final String? dump = await const LastReadStore().readDump();
    if (!mounted) {
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        backgroundColor: t.elevated,
        title: Text('آخر قراءة إن بودي — اللي الكاميرا قرأته',
            style: AppText.title(t, size: 15)),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SelectableText(
                text ?? 'لا توجد قراءة محفوظة على هذا الجهاز بعد.',
                key: const Key('last-read-text'),
                style: AppText.meta(t, size: 13),
              ),
              const SizedBox(height: 12),
              // The words with their boxes and the picture's size, so the
              // phone's own grouping can be read instead of guessed at.
              SelectableText(
                dump ?? 'لا توجد بيانات كلمات محفوظة.',
                key: const Key('last-read-dump'),
                style: AppText.meta(t, size: 11),
              ),
            ],
          ),
        ),
        actions: <Widget>[
          // The library's source and licence live here, not on a screen a
          // member browses: he does not care where the data came from, and a
          // repo link in a consumer app is our internals on his phone.
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const ExerciseCreditsScreen()));
            },
            child: Text('المصدر والترخيص', style: AppText.label(t, size: 13)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('قفل', style: AppText.label(t, size: 13)),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmSignOut() async {
    final AppTokens t = TokensScope.of(context);
    final bool? sure = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialog) => AlertDialog(
        backgroundColor: t.surface,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.cardAll),
        content: Text(
          'سيتم الخروج من الحساب والعودة إلى شاشة الدخول. '
          'البيانات المحفوظة على هذا الجهاز تبقى كما هي، وستحتاج بيانات الدخول '
          'مرة أخرى. هل تريد المتابعة؟',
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
    if (sure == true && mounted) {
      await AuthScope.of(context).signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final ProfilePhoto? photo = PhotoScope.maybeOf(context);
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<Member>(
          future: _member,
          builder: (BuildContext context, AsyncSnapshot<Member> snap) {
            final Member? member = snap.data;
            return ListView(
              padding: const EdgeInsets.only(bottom: AppSpace.xxl),
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.lg,
                    AppSpace.lg,
                    AppSpace.lg,
                    AppSpace.md,
                  ),
                  child: Row(
                    children: <Widget>[
                      MemberAvatar(
                        name: member?.name ?? '',
                        photo: photo?.bytes,
                        size: 52,
                      ),
                      const SizedBox(width: AppSpace.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              member?.name ?? ' ',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.h2(t, size: 18),
                            ),
                            if (member != null) ...<Widget>[
                              const SizedBox(height: 2),
                              Text(member.memberCode,
                                  style: AppText.caption(t)),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                _Row(
                  rowKey: const Key('account-edit-profile'),
                  icon: Icons.edit_outlined,
                  label: 'تعديل البروفايل',
                  onTap: () => _open(EditProfileScreen(
                    api: widget.api,
                    auth: AuthScope.of(context),
                  )),
                ),
                _Row(
                  rowKey: const Key('account-photo'),
                  icon: Icons.account_circle_outlined,
                  label: 'صورة البروفايل',
                  onTap: () => _open(const ProfilePhotoScreen()),
                ),
                _Row(
                  rowKey: const Key('account-my-points'),
                  icon: Icons.stars_outlined,
                  label: 'النقاط',
                  onTap: () => _open(MyPointsScreen(api: widget.api)),
                ),
                _Row(
                  rowKey: const Key('account-subscription'),
                  icon: Icons.card_membership_outlined,
                  label: 'Forma Radar Premium',
                  hint: 'اشتراك التطبيق، مش اشتراك الجيم',
                  onTap: () => _open(SubscriptionScreen(api: widget.api)),
                ),
                // The card he shows at the door, and the periods he paid for.
                // It used to live behind the calendar tab; the tab is gone and
                // this is where he looks for it.
                _Row(
                  rowKey: const Key('account-membership-card'),
                  icon: Icons.badge_outlined,
                  label: 'كارت العضوية',
                  hint: 'الكارت اللي بتوريه في الجيم',
                  onTap: () => _open(MembershipCardScreen(
                    api: widget.api,
                    onOpenGym: (_) {},
                    ledger: MemberLedgerRepository.tryForApp(),
                    memberId: member?.id ?? '',
                    requests: MembershipRequestsRepository.tryForApp(),
                  )),
                ),
                _Row(
                  rowKey: const Key('account-notices'),
                  icon: Icons.notifications_none,
                  label: 'الإشعارات',
                  onTap: () => _open(NoticeInboxScreen(
                    api: widget.api,
                    scope: NoticeScope(NoticeRole.member, member?.id ?? ''),
                  )),
                ),
                _Row(
                  rowKey: const Key('account-security'),
                  icon: Icons.lock_outline,
                  label: 'الأمان وكلمة السر',
                  onTap: () => _open(PasswordResetScreen(auth: AuthScope.of(context))),
                ),
                _Row(
                  rowKey: const Key('account-appearance'),
                  icon: Icons.dark_mode_outlined,
                  label: 'المظهر',
                  onTap: () => _open(AppearanceScreen(
                    onToggleTheme: widget.onToggleTheme,
                  )),
                ),
                _Row(
                  rowKey: const Key('account-groups'),
                  icon: Icons.groups_outlined,
                  label: 'الجروبات',
                  onTap: () => _open(CommunityScreen(api: widget.api)),
                ),
                _Row(
                  rowKey: const Key('account-invite'),
                  icon: Icons.card_giftcard,
                  label: 'ادعُ صاحبك',
                  onTap: () => _open(const ReferralScreen()),
                ),
                // The other side of a scan: a gym that scanned his code is
                // waiting here for his answer, and nothing is shared until he
                // gives it.
                _Row(
                  rowKey: const Key('account-provider-requests'),
                  icon: Icons.qr_code_scanner,
                  label: 'طلبات الجيمات',
                  onTap: _openProviderRequests,
                ),
                _Row(
                  rowKey: const Key('account-apply-gym'),
                  icon: Icons.storefront_outlined,
                  label: 'قدّم جيمك',
                  onTap: () => _open(ProviderApplicationScreen(api: widget.api)),
                ),
                // The owner's rows exist only for the owner: the dashboard, and
                // the one-time code that is still unclaimed in this build.
                if (_isPlatformAdmin)
                  _Row(
                    rowKey: const Key('account-admin-door'),
                    icon: Icons.admin_panel_settings_outlined,
                    label: 'لوحة الإدارة',
                    onTap: () => _open(AdminHomeScreen(api: widget.api)),
                  ),
                if (!_isOwner && ownerBootstrapCode.isNotEmpty)
                  _Row(
                    rowKey: const Key('account-owner-code'),
                    icon: Icons.vpn_key_outlined,
                    label: 'كود المالك',
                    onTap: () => _open(const OwnerCodeScreen()),
                  ),
                _ShareBlock(link: _link),
                if (demoData)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.lg,
                      AppSpace.lg,
                      AppSpace.lg,
                      0,
                    ),
                    child: Text(
                      'هذه النسخة تجريبية: الصالات والفروع والأسعار والاشتراكات '
                      'بيانات تجريبية، والدفع لا يتم ولا تُحوَّل أي مبالغ.',
                      style: AppText.caption(t, size: 13).copyWith(
                        color: t.textFaint,
                        height: 1.5,
                      ),
                    ),
                  ),
                // A destructive row is not one more row in the list: it sits
                // apart, under its own rule, in the danger colour.
                const SizedBox(height: AppSpace.lg),
                Container(height: 1, color: t.border),
                const SizedBox(height: AppSpace.sm),
                _Row(
                  rowKey: const Key('account-sign-out'),
                  icon: Icons.logout,
                  label: 'الخروج من الحساب',
                  hint: 'تحتاج بيانات الدخول مرة أخرى',
                  danger: true,
                  onTap: _confirmSignOut,
                ),
                const SizedBox(height: AppSpace.lg),
                // The last read as the recogniser saw it is raw text off a
                // member's own sheet. It exists so a wrong reading can be
                // screenshotted and fixed, so it sits behind a build flag and
                // is not reachable in a build that ships.
                Center(
                  child: debugTools
                      ? Semantics(
                          // A long press is invisible to a screen reader, so
                          // the action is announced by name as well.
                          label: 'نسخة التطبيق $appVersion. اضغط مطوّلًا لعرض '
                              'آخر قراءة.',
                          button: true,
                          onLongPress: () => _showLastRead(t),
                          child: GestureDetector(
                            key: const Key('account-version'),
                            onLongPress: () => _showLastRead(t),
                            child: Text(
                              'Forma Radar · نسخة $appVersion',
                              style: AppText.caption(t, size: 13),
                            ),
                          ),
                        )
                      : Text(
                          'Forma Radar · نسخة $appVersion',
                          key: const Key('account-version'),
                          style: AppText.caption(t, size: 13),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// One line of the list: icon, label, and the whole row is the target.
class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.label,
    required this.onTap,
    this.rowKey,
    this.hint,
    this.danger = false,
  });

  final IconData icon;
  final String label;

  /// One grey line under the label, for rows whose name alone leaves him
  /// guessing what opens. Two memberships in the same list is exactly that.
  final String? hint;
  final VoidCallback onTap;
  final Key? rowKey;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    final Color ink = danger ? t.danger : t.text;
    return Column(
      children: <Widget>[
        InkWell(
          key: rowKey,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.lg,
              vertical: AppSpace.lg,
            ),
            child: Row(
              children: <Widget>[
                Icon(icon, size: 21, color: danger ? t.danger : t.textMuted),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        label,
                        // Two lines, not one: an Arabic label is longer than
                        // its English and an ellipsis in the middle of a word
                        // reads as a different word.
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.label(t, size: 14.5).copyWith(color: ink),
                      ),
                      if (hint != null) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          hint!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption(t, size: 13)
                              .copyWith(height: 1.5),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                // A row that opens a screen has to look like it opens one.
                // Directional, so it mirrors itself for RTL.
                GymIcon(GymIcons.chevron, size: 16, color: t.textMuted),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: AppSpace.lg + 21 + 12),
          child: Container(height: 1, color: t.border),
        ),
      ],
    );
  }
}

/// The share block: a small heading, one grey line saying what the link is, the
/// link itself, and a full-width copy button.
class _ShareBlock extends StatelessWidget {
  const _ShareBlock({required this.link});

  final Future<Uri?>? link;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = TokensScope.of(context);
    return FutureBuilder<Uri?>(
      future: link,
      builder: (BuildContext context, AsyncSnapshot<Uri?> snap) {
        final Uri? uri = snap.data;
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.lg,
            AppSpace.lg,
            AppSpace.lg,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('لينكك', style: AppText.label(t, size: 13)),
              const SizedBox(height: 4),
              Text(
                'اللي يفتحه بيدخل التطبيق بكودك، والنقطة بتيجي عليك.',
                style: AppText.caption(t, size: 13).copyWith(
                  color: t.textFaint,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: AppSpace.sm),
              if (uri == null)
                Text(
                  snap.connectionState == ConnectionState.done
                      ? 'اللينك لسه مش جاهز.'
                      : '…',
                  style: AppText.body(t, size: 13).copyWith(
                    color: t.textMuted,
                  ),
                )
              else
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: SelectableText(
                    uri.toString(),
                    key: const Key('account-share-link'),
                    style: AppText.body(t, size: 13).copyWith(
                      color: t.text,
                    ),
                  ),
                ),
              const SizedBox(height: AppSpace.sm),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  key: const Key('account-copy-link'),
                  onPressed: uri == null
                      ? null
                      : () async {
                          await Clipboard.setData(
                              ClipboardData(text: uri.toString()));
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('اللينك اتنسخ.')),
                            );
                          }
                        },
                  style: TextButton.styleFrom(
                    backgroundColor: t.surfaceAlt,
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadius.smAll,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: Text(
                    'انسخ اللينك',
                    style: AppText.label(t, size: 13).copyWith(color: t.text),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
