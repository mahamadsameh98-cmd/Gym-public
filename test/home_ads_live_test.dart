// An ad the admin writes shows up on the member's home without a restart.
//
// The home listens to the ads source rather than reading it once, so a document
// that lands in the database reaches the member's screen while he is on it.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/ads/ads_source.dart';
import 'package:gym_reach/data/auth/auth_scope.dart';
import 'package:gym_reach/data/auth/mock_auth_service.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/data/payment/payment_service.dart';
import 'package:gym_reach/data/profile_photo.dart';
import 'package:gym_reach/data/sync/mock_sync_engine.dart';
import 'package:gym_reach/data/sync/sync_scope.dart';
import 'package:gym_reach/features/home/customer_home_screen.dart';
import 'package:gym_reach/models/ad.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _PushableAds implements AdsSource {
  _PushableAds(this._initial);

  final List<SponsoredAd> _initial;
  final StreamController<List<SponsoredAd>> _rows =
      StreamController<List<SponsoredAd>>.broadcast();
  final List<String> shown = <String>[];

  @override
  Stream<List<SponsoredAd>> watch() => (() async* {
        yield _initial;
        yield* _rows.stream;
      })().asBroadcastStream();

  void push(List<SponsoredAd> ads) => _rows.add(ads);

  final List<String> tapped = <String>[];

  @override
  Future<bool> recordImpression(String adId) async {
    shown.add(adId);
    return true;
  }

  @override
  Future<bool> recordTap(String adId) async {
    tapped.add(adId);
    return true;
  }
}

SponsoredAd _ad(String id, String headline) => SponsoredAd(
      id: id,
      gymId: 'iron-house',
      gymName: 'أيرون هاوس',
      headline: headline,
      offer: 'العرض لآخر الشهر.',
      target: AdTarget.gym,
      targetRef: 'iron-house',
      startsAt: DateTime.now().subtract(const Duration(days: 1)),
      endsAt: DateTime.now().add(const Duration(days: 10)),
      active: true,
      placement: AdPlacement.end,
    );

Widget _app(MockApiClient api, MockAuthService auth, AdsSource source) =>
    AuthScope(
      auth: auth,
      child: PaymentScope(
        payments: MockPaymentService(latency: Duration.zero),
        child: SyncScope(
          engine: MockSyncEngine(latency: Duration.zero),
          child: TokensScope(
            tokens: const NavyTokens(),
            child: PhotoScope(
              photo: ProfilePhoto(api),
              child: MaterialApp(
                theme: buildAppTheme(const NavyTokens()),
                builder: (BuildContext context, Widget? child) => Directionality(
                  textDirection: TextDirection.rtl,
                  child: child ?? const SizedBox.shrink(),
                ),
                home: CustomerHomeScreen(
                  api: api,
                  adsSource: source,
                  onOpenGym: (String _) {},
                  onOpenCoach: (String _) {},
                  onOpenAccount: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets('an ad written while he is on the home appears in its placement',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(360, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final MockAuthService auth = MockAuthService(latency: Duration.zero);
    await auth.signUp(
      email: 'member@example.com',
      password: 'Correct-Horse-9',
      name: 'عضو',
      area: 'المعادي',
      city: 'القاهرة',
    );
    await api.setActiveAccount('member@example.com', name: 'عضو');

    final _PushableAds source = _PushableAds(<SponsoredAd>[_ad('AD-1', 'عرض قديم')]);
    await tester.pumpWidget(_app(api, auth, source));
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    expect(find.text('عرض قديم'), findsOneWidget);
    // Showing it is what counts as an impression.
    expect(source.shown, contains('AD-1'));

    // The admin writes a second one; it reaches the member's screen as it is.
    source.push(<SponsoredAd>[_ad('AD-1', 'عرض قديم'), _ad('AD-2', 'عرض جديد')]);
    for (int i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    // Two ads rotate on the ad's own duration, so the second one is on screen
    // after its turn comes round.
    await tester.pump(const Duration(seconds: 6));
    for (int i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    expect(find.text('عرض جديد'), findsOneWidget);
    expect(source.shown, contains('AD-2'));
  });

  testWidgets('opening the ad counts a tap, once, next to the view',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(360, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    final MockAuthService auth = MockAuthService(latency: Duration.zero);
    await auth.signUp(
      email: 'member@example.com',
      password: 'Correct-Horse-9',
      name: 'عضو',
      area: 'المعادي',
      city: 'القاهرة',
    );
    await api.setActiveAccount('member@example.com', name: 'عضو');
    final _PushableAds source =
        _PushableAds(<SponsoredAd>[_ad('AD-1', 'عرض قديم')]);
    await tester.pumpWidget(_app(api, auth, source));
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    expect(source.shown, contains('AD-1'), reason: 'the view is counted');
    await tester.tap(find.byKey(const Key('ad-card-AD-1')));
    // The slot rotates on a timer, so the tree never settles: pump frames.
    for (int i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    expect(source.tapped, contains('AD-1'),
        reason: 'a tap is what the advertiser needs to know about');
  });
}
