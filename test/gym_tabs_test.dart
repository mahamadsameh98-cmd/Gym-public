// One tab per function, one permission per tab, one sentence per tab.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/features/dashboards/gym_tabs.dart';

void main() {
  test('the owner sees every tab in the order the reference sets', () {
    final List<GymTab> tabs = visibleGymTabs(<String>{}, owner: true);
    expect(tabs.map((GymTab t) => t.label).toList(), <String>[
      'الرئيسية',
      'الاشتراكات',
      'الكاشير',
      'الأعضاء',
      'الخطط',
      'الفروع',
      'العروض',
      'الإشعارات',
      'إعلاناتك',
      'البحث',
      'الإعدادات',
    ]);
  });

  test('a staff member sees only the tabs he was granted', () {
    final List<GymTab> desk =
        visibleGymTabs(<String>{'cashier'});
    expect(desk, <GymTab>[GymTab.cashier]);
    // Nothing granted is a closed dashboard, not an open one.
    expect(visibleGymTabs(<String>{}), isEmpty);
  });

  test('every tab explains itself and names its permission', () {
    for (final GymTab tab in GymTab.values) {
      expect(tab.explanation.trim().isNotEmpty, isTrue, reason: tab.label);
      expect(tab.permission.trim().isNotEmpty, isTrue, reason: tab.label);
    }
    // The cashier stands alone, as the reference says.
    expect(GymTab.cashier.permission, 'cashier');
  });
}
