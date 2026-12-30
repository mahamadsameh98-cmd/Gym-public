import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';

import 'app_shell.dart';
import 'data/api_client.dart';
import 'data/plans/gym_plans_source.dart';
import 'data/booking/bookings_source.dart';
import 'data/auth/auth_service.dart';
import 'data/auth/firebase_auth_service.dart';
import 'data/demo_flags.dart';
import 'data/auth/auth_scope.dart';
import 'data/auth/guest_browsing_store.dart';
import 'data/auth/guest_scope.dart';
import 'data/auth/mock_auth_service.dart';
import 'data/sync/mock_sync_engine.dart';
import 'data/sync/sync_engine.dart';
import 'data/sync/sync_scope.dart';
import 'data/coach_media_store.dart';
import 'data/gym_rating_store.dart';
import 'data/platform_fees_store.dart';
import 'data/notifications/notice_dispatcher.dart';
import 'data/location/device_location.dart';
import 'data/ledger/firestore_subscription_store.dart';
import 'data/subscription_store.dart';
import 'data/mock_api_client.dart';
import 'data/providers/provider_access.dart';
import 'data/payment/payment_service.dart';
import 'data/theme_store.dart';
import 'data/referral_store.dart';
import 'data/profile_photo.dart';
import 'features/auth/welcome_screen.dart';
import 'features/dashboards/provider_dashboard_screen.dart';
import 'models/admin_dashboard.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// Root of the app.
///
/// Four things live here and nowhere else:
///   * the token set, which is the only source of colour in the app and can be
///     switched at runtime from "حسابي" or the home header;
///   * the member's profile photo, shared by the greeting and the account
///     screen;
///   * the single [ApiClient], the one place a real backend gets wired in;
///   * the text direction. The app is Arabic first, so it runs right to left;
///     every layout below uses direction-aware edges so an English build is a
///     locale switch, not a rewrite.
///
/// Replacing [MockApiClient] with an implementation of [ApiClient] is the whole
/// job of connecting this app to a server. No screen changes.

class GymReachApp extends StatefulWidget {
  const GymReachApp({
    super.key,
    this.themeStore,
    this.startDark = true,
    this.auth,
  });

  /// The identity seam, for a test that needs to drive the gate with a service
  /// it controls. Null means the build decides: the real project when the
  /// build asked for it, the device's own store otherwise.
  final AuthService? auth;

  /// Where the light or dark choice is kept. Null in tests and previews, which
  /// keep the choice for the session only.
  final ThemeStore? themeStore;

  /// The stored choice, read before the first frame.
  final bool startDark;

  @override
  State<GymReachApp> createState() => _GymReachAppState();
}

class _GymReachAppState extends State<GymReachApp> {
  /// The app's data layer, with the stores that survive a restart: the member
  /// record per account, and each coach's photo and ratings.
  final ApiClient _api = MockApiClient(
    coachMedia: PrefsCoachMediaStore(),
    gymRatingStore: PrefsGymRatingStore(),
    // The member's purchases live in the database when there is one: a
    // subscription that disappears on restart is a member who paid for nothing.
    // With no project the device store is still the whole answer.
    // Both copies, always: the device one so a subscription survives a sign-in
    // whose account write did not land, and the database one so it survives a
    // new phone.
    subscriptionStore: LayeredSubscriptionStore(
      local: PrefsSubscriptionStore(),
      remote: FirestoreSubscriptionStore.tryForApp(),
    ),
    platformFeesStore: PrefsPlatformFeesStore(),
    // Local notifications today: the app raises them itself, with the device's
    // default sound. A remote sender attaches to the same dispatcher later.
    notices: NoticeDispatcher(local: LocalDeviceNotifier()),
    // One fix, only when the member agrees to location.
    deviceLocation: GeolocatorDeviceLocation(),
    // A gym's plans come from its own documents when there is a database.
    // With no project the seeded offers stay, exactly as before.
    plansSource: FirestoreGymPlansSource.tryForApp(),
    // The member's bookings are written to the database before he is told the
    // booking exists, and read back from it, so a reinstall or a second phone
    // still has them. No project keeps them on the device as before.
    bookingsSource: FirestoreBookingsSource.tryForApp(),
  );

  /// The identity seam. Swapping this for the server implementation is the only
  /// change sign in needs; see ARCHITECTURE.md.
  /// Accounts on the real project when the build asks for them, and the
  /// device's own store otherwise. One switch, so no screen knows which.
  late final AuthService _auth = widget.auth ??
      (firebaseAccounts ? FirebaseAuthService() : MockAuthService());

  /// The sync seam. Local storage stays the source of truth; this carries the
  /// small changes up on a cadence.
  final SyncEngine _sync = MockSyncEngine();

  /// The payment seam. The real gateway is not chosen yet, so this resolves
  /// instantly and moves no money; see data/payment/payment_service.dart.
  final PaymentService _payments = MockPaymentService();
  final AppLinks _invites = AppLinks();
  StreamSubscription<Uri>? _inviteSubscription;
  String? _referralCode;
  void _receiveInvite(Uri? uri) {
    final code = ReferralStore.fromLink(uri);
    if (mounted && code != null && code != _referralCode)
      setState(() {
        _referralCode = code;
      });
  }

  Future<void> _listenForInvites() async {
    try {
      _inviteSubscription =
          _invites.uriLinkStream.listen(_receiveInvite, onError: (Object _) {});
      _receiveInvite(await _invites.getInitialLink());
    } catch (_) {}
  }

  final ValueNotifier<int> _tab = ValueNotifier<int>(0);
  late final ProfilePhoto _photo = ProfilePhoto(_api);
  late AppTokens _tokens =
      widget.startDark ? const NavyTokens() : const IvoryTokens();

  @override
  void initState() {
    super.initState();
    _photo.load();
    _sync.start();
    unawaited(_listenForInvites());
  }

  @override
  void dispose() {
    _sync.stop();
    _inviteSubscription?.cancel();
    _tab.dispose();
    _photo.dispose();
    super.dispose();
  }

  void _toggleTheme() {
    setState(() {
      _tokens = _tokens.isDark ? const IvoryTokens() : const NavyTokens();
    });
    widget.themeStore?.writeDark(_tokens.isDark);
  }

  @override
  Widget build(BuildContext context) {
    return AuthScope(
      auth: _auth,
      child: PaymentScope(
        payments: _payments,
        child: SyncScope(
          engine: _sync,
          child: TokensScope(
            tokens: _tokens,
            child: PhotoScope(
              photo: _photo,
              child: AppTabs(
                openTab: (int index) => _tab.value = index,
                child: MaterialApp(
                  scrollBehavior: const AppScrollBehavior(),
                  title: 'Forma Radar',
                  debugShowCheckedModeBanner: false,
                  theme: buildAppTheme(_tokens),
                  builder: (BuildContext context, Widget? child) {
                    return Directionality(
                      textDirection: TextDirection.rtl,
                      child: child ?? const SizedBox.shrink(),
                    );
                  },
                  home: _SignedIn(
                    auth: _auth,
                    api: _api,
                    referralCode: _referralCode,
                    signedIn: AppShell(
                      api: _api,
                      tab: _tab,
                      onToggleTheme: _toggleTheme,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows the app when there is a session and the sign-in screen when there is
/// not, and follows the session for the life of the process.
class _SignedIn extends StatefulWidget {
  const _SignedIn({
    required this.auth,
    required this.api,
    required this.signedIn,
    this.referralCode,
  });

  final AuthService auth;
  final ApiClient api;
  final Widget signedIn;
  final String? referralCode;

  @override
  State<_SignedIn> createState() => _SignedInState();
}

class _SignedInState extends State<_SignedIn> {
  /// The session, with the member record switched to that account before the
  /// first screen reads it. One member per account: a second sign-up must not
  /// rewrite the first account's profile.
  late Future<Session?> _session = _loadSession();

  Future<Session?> _loadSession() async {
    final Session? session = await widget.auth.current();
    // The flag is read before the first frame, so a guest who looked at gyms
    // last night lands in the app and not on the welcome screen.
    _browsing = session == null && await const GuestBrowsingStore().read();
    if (session != null) {
      widget.api.setSuperAdmin(session.isSuperAdmin);
      await widget.api.setActiveAccount(session.email, name: session.name);
    }
    return session;
  }

  StreamSubscription<Session?>? _authSubscription;
  int _sessionEpoch = 0;

  /// Set when a stranger asks to look around before he has an account. It only
  /// ever opens the shell: every screen that would write something for him
  /// still asks him to register first, through [GuestScope].
  bool _browsing = false;

  @override
  void initState() {
    super.initState();
    _authSubscription = widget.auth.changes.listen((session) async {
      final epoch = ++_sessionEpoch;
      if (session == null) {
        widget.api.clearActiveAccount();
      } else {
        // An account arrived: the guest flag has done its job and is cleared,
        // so the next launch is the member's own.
        if (_browsing) {
          _browsing = false;
          await const GuestBrowsingStore().clear();
        }
        widget.api.setSuperAdmin(session.isSuperAdmin);
        await widget.api.setActiveAccount(session.email, name: session.name);
      }
      if (mounted && epoch == _sessionEpoch) {
        setState(() {
          _session = Future<Session?>.value(session);
        });
      }
    }, onError: (Object _) async {
      // A stream that errors is a stream that stops. Falling back to a direct
      // read keeps a signed-in member inside the app instead of dropping him
      // back on the sign-in screen with a session the server already gave him.
      final Session? session = await widget.auth.current();
      if (!mounted) {
        return;
      }
      if (session != null) {
        widget.api.setSuperAdmin(session.isSuperAdmin);
        await widget.api.setActiveAccount(session.email, name: session.name);
      }
      if (mounted) {
        setState(() {
          _session = Future<Session?>.value(session);
        });
      }
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Session?>(
      future: _session,
      builder: (BuildContext context, AsyncSnapshot<Session?> snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const SizedBox.shrink();
        }
        final Session? session = snap.data;
        if (session == null) {
          if (!_browsing) {
            return WelcomeScreen(
                auth: widget.auth,
                api: widget.api,
                onBrowse: () {
                  const GuestBrowsingStore().remember();
                  setState(() => _browsing = true);
                });
          }
          return GuestScope(guest: true, child: widget.signedIn);
        }
        return ProviderGate(
          api: widget.api,
          session: session,
          signedIn: widget.signedIn,
          onSignOut: () => AuthScope.of(context).signOut(),
        );
      },
    );
  }
}

/// What a provider sees while the platform has its dashboard closed.
class ProviderAccessClosedScreen extends StatelessWidget {
  const ProviderAccessClosedScreen({super.key, required this.onSignOut});

  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                const Text(
                  'لوحة المقدم مقفولة',
                  key: Key('provider-access-closed'),
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                const Text(
                  'المنصة قافلة لوحة التحكم بتاعتك دلوقتي. كلّم إدارة المنصة وهي تفتحها تاني.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                TextButton(
                  key: const Key('provider-access-signout'),
                  onPressed: onSignOut,
                  child: const Text('تسجيل الخروج'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Where a session lands. An invited provider's address is their account, so
/// they open straight onto their own dashboard: no member tabs, no switcher,
/// and a sign-out in the header because the dashboard is the whole app for
/// them. Everyone else gets the member app.
class ProviderGate extends StatefulWidget {
  const ProviderGate({
    super.key,
    required this.api,
    required this.session,
    required this.signedIn,
    required this.onSignOut,
  });

  final ApiClient api;
  final Session session;
  final Widget signedIn;
  final VoidCallback onSignOut;

  @override
  State<ProviderGate> createState() => _ProviderGateState();
}

class _ProviderGateState extends State<ProviderGate> {
  // Resolved once: a future built inside build() restarts on every rebuild and
  // the gate never settles.
  late final Future<List<Object?>> _resolved = _resolve();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Object?>>(
      future: _resolved,
      builder: (BuildContext context, AsyncSnapshot<List<Object?>> snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const SizedBox.shrink();
        }
        final ProviderInvite? invite = snap.data?[0] as ProviderInvite?;
        if (invite == null) {
          return widget.signedIn;
        }
        final bool open = snap.data?[1] == true;
        if (!open) {
          // Access off means the dashboard is not there: not a greyed version
          // of it, and no member tabs either. The platform closed it, and only
          // the platform opens it again.
          return ProviderAccessClosedScreen(onSignOut: widget.onSignOut);
        }
        return ProviderDashboardScreen(
          api: widget.api,
          providerId: invite.providerId,
          onSignOut: widget.onSignOut,
        );
      },
    );
  }

  Future<List<Object?>> _resolve() async {
    // With Firebase up the door is the invite the approval wrote, so an
    // applicant who is approved while he is looking at a pending screen opens
    // his dashboard on the next sign-in, on any device.
    final ProviderAccess access = ProviderAccess.forApp(widget.api);
    final ProviderInvite? invite = await access.inviteFor(widget.session.email);
    if (invite == null) {
      return <Object?>[null, false];
    }
    final bool open = await access.accessOpen(invite.providerId);
    return <Object?>[invite, open];
  }
}
