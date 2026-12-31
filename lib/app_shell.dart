import 'package:flutter/material.dart';

import 'features/gyms/gyms_screen.dart';
import 'features/chat/chat_list_screen.dart';

import 'data/ledger/member_ledger_repository.dart';
import 'data/ledger/membership_requests_repository.dart';

import 'data/api_client.dart';
import 'data/ad_reveal_store.dart';
import 'data/auth/auth_scope.dart';
import 'data/auth/guest_scope.dart';
import 'data/auth/auth_service.dart';
import 'data/entitlements/entitlements.dart';
import 'features/ads/full_screen_ad.dart';
import 'models/ad.dart';
import 'features/account/account_screen.dart';
import 'features/auth/guest_tab_block.dart';
import 'features/progress/my_progress_screen.dart';
import 'features/coaches/coach_profile_screen.dart';
import 'features/gym_profile/gym_profile_screen.dart';
import 'features/home/customer_home_screen.dart';
import 'features/membership_card/membership_card_screen.dart';
import 'widgets/bottom_nav.dart';
import 'widgets/mock_runtime_banner.dart';

/// Lets a pushed route move the shell to another tab. It sits above
/// MaterialApp, so the confirmation screen can send the member to "حجوزاتي"
/// even though it lives on top of the shell.
class AppTabs extends InheritedWidget {
  const AppTabs({super.key, required this.openTab, required super.child});

  final ValueChanged<int> openTab;

  static void open(BuildContext context, int index) {
    context.dependOnInheritedWidgetOfExactType<AppTabs>()?.openTab(index);
  }

  @override
  bool updateShouldNotify(AppTabs oldWidget) => false;
}

/// The four tabs and the bar under them. Screens inside a tab never draw their
/// own navigation; anything that is a whole journey (gym, plans, booking,
/// payment, confirmation) is pushed on top of the shell instead.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.api,
    required this.tab,
    required this.onToggleTheme,
  });

  final ApiClient api;

  /// Owned by the app, so a pushed route can change tabs through [AppTabs].
  final ValueNotifier<int> tab;
  final VoidCallback onToggleTheme;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  /// Bumped whenever "حجوزاتي" is opened, so the list reloads after a booking
  /// and on a second tap of the tab.
  int _cardVersion = 0;

  /// One sponsored popup per app open, and only once: this is set the moment it
  /// is shown, so a rebuild or a tab change cannot raise it again.
  bool _adPopupShown = false;

  @override
  /// The signed-in account's uid, which is what the database keys a member's
  /// own records by. Empty until the session is read, and the card then shows
  /// only what the device knows.
  String _uid = '';

  void initState() {
    super.initState();
    _index = widget.tab.value;
    widget.tab.addListener(_onTabChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowAd());
    WidgetsBinding.instance.addPostFrameCallback((_) => _readUid());
  }

  Future<void> _readUid() async {
    if (!mounted) {
      return;
    }
    final Session? session = await AuthScope.of(context).current();
    if (!mounted || session == null) {
      return;
    }
    setState(() => _uid = session.memberId);
  }

  @override
  void dispose() {
    widget.tab.removeListener(_onTabChanged);
    super.dispose();
  }

  void _onTabChanged() {
    if (!mounted || widget.tab.value == _index) {
      return;
    }
    setState(() {
      _index = widget.tab.value;
      if (_index == 2) {
        _cardVersion++;
      }
    });
  }

  void _select(int index) {
    if (widget.tab.value != index) {
      widget.tab.value = index;
      return;
    }
    setState(() {
      if (index == 2) {
        _cardVersion++;
      }
    });
  }

  void _openCoach(String coachId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            CoachProfileScreen(api: widget.api, coachId: coachId),
      ),
    );
  }

  /// The full-screen ad: once every few app opens per account, never for
  /// Premium, and only once the member is inside the app.
  Future<void> _maybeShowAd() async {
    if (_adPopupShown || !mounted) {
      return;
    }
    // Not on a guest's first screen. He has not decided he wants the app yet,
    // and a full-screen ad is the fastest way to make that decision a no.
    if (GuestScope.of(context)) {
      return;
    }
    _adPopupShown = true;
    final AuthService auth = AuthScope.of(context);
    final Session? session = await auth.current();
    if (!mounted) {
      return;
    }
    // Premium never sees this screen. It still sees the in-page banner and the
    // in-page ads, which are not this ad.
    final Entitlements entitlements = await widget.api.entitlements();
    if (!mounted || entitlements.isPremium) {
      return;
    }
    final bool due =
        await AdRevealStore().noteOpen(session?.memberId ?? 'guest');
    if (!mounted || !due) {
      return;
    }
    final List<SponsoredAd> ads = await widget.api.ads();
    if (ads.isEmpty || !mounted) {
      return;
    }
    await showFullScreenAd(
      context,
      ads.first,
      onOpenTarget: (SponsoredAd ad) {
        if (ad.target == AdTarget.gym) {
          _openGym(ad.targetRef);
        }
      },
    );
  }

  void _openGym(String gymId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            GymProfileScreen(api: widget.api, gymId: gymId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // The tabs a guest is not shown: they exist only for a member, and an
    // empty version of them is a dead end. The gyms, the coaches and the
    // home list stay open to him.
    if (GuestScope.of(context)) {
      if (_index == 1) {
        return const GuestTabBlock(
          title: 'متابعة التمارين',
          body: 'التمارين اللي عملتها، وقياسات InBody، وأهدافك - كلها بتتحفظ '
              'لما يكون عندك حساب.',
        );
      }
      if (_index == 1) {
        return const GuestTabBlock(
          title: 'تقدّمي',
          body: 'التمارين اللي عملتها، وقياسات InBody، وأهدافك - كلها بتتحفظ '
              'لما يكون عندك حساب.',
        );
      }
      if (_index == 2) {
        return const GuestTabBlock(
          title: 'استكشف',
          body: 'الجيمات القريبة منك، بمواعيدها وأسعارها، بتظهر لما تسمح '
              'باللوكيشن أو تدوّر باسمها.',
        );
      }
      if (_index == 3) {
        return const GuestTabBlock(
          title: 'الرسائل',
          body: 'كلامك مع الجيمات والمدربين بيفضل في مكان واحد، بعد ما تعمل حساب.',
        );
      }
      if (_index == 4) {
        return const GuestTabBlock(
          title: 'حسابك',
          body: 'سجل عشان تشترك، وتدخل الجيم، وتكلّم المدربين، وتلاقي كل حاجة في '
              'مكان واحد.',
        );
      }
    }
    return Scaffold(
      body: Column(
        children: <Widget>[
          // The tabs whose data lives only in memory get the warning; the ones
          // whose numbers are on the device (تقدّمي, حسابك) do not, because
          // there the warning would be false.
          MockRuntimeBanner(
            onMock: apiIsMock(widget.api),
            memoryOnly: _index == 0 || _index == 2 || _index == 3,
          ),
          Expanded(
            child: IndexedStack(
              index: _index,
              children: <Widget>[
          CustomerHomeScreen(
            api: widget.api,
            onOpenGym: _openGym,
            onOpenCoach: _openCoach,
            onOpenAccount: () => _select(3),
          ),
          // Everything of his in one place: the InBody flow, this month's
          // visits, his goals and what the readings add up to.
          MyProgressScreen(api: widget.api),
          // What is out there: the gyms, nearest first.
          GymsScreen(api: widget.api),
          // Who he is talking to: the gyms and the coaches, in one list. The
          // notices from them are a row on حسابي, not a door of their own.
          ChatListScreen(api: widget.api),
          AccountScreen(api: widget.api, onToggleTheme: widget.onToggleTheme),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: AppBottomNav(index: _index, onSelect: _select),
    );
  }
}
