// The sponsored ad is the owner's: written in the admin panel, live on the
// member home the moment it is written, and closable from the same panel.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/dashboards/gym_ad_composer_screen.dart';
import 'package:gym_reach/models/ad.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('the owner writes an ad and it runs on the home screen',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient api = MockApiClient(latency: Duration.zero);

    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(TokensScope(
      tokens: const NavyTokens(),
      child: MaterialApp(
        theme: buildAppTheme(const NavyTokens()),
        home: GymAdComposerScreen(api: api),
      ),
    ));
    await tester.pumpAndSettle();

    // The owner picks the gym, so no gym id is passed in.
    expect(find.text('انشره 30 يوم'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'عرض المنصة');
    await tester.enterText(find.byType(TextField).at(1), 'أسبوع تجربة للزوار');
    await tester.ensureVisible(find.text('انشره 30 يوم'));
    await tester.pump();
    await tester.tap(find.text('انشره 30 يوم'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    final List<SponsoredAd> live = await api.ads();
    expect(live.any((SponsoredAd a) => a.headline == 'عرض المنصة'), isTrue,
        reason: 'the owner-written ad should be live without a second step');
    // And it can be closed from the panel like any other.
    final SponsoredAd mine =
        live.firstWhere((SponsoredAd a) => a.headline == 'عرض المنصة');
    await api.endAd(mine.id);
    final List<SponsoredAd> after = await api.ads();
    expect(after.any((SponsoredAd a) => a.headline == 'عرض المنصة'), isFalse);
  });
}
