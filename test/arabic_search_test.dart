// One normaliser for every searchable list: the letters that look alike are the
// same letter, and tashkeel does not hide a name.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/api_client.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/coach.dart';
import 'package:gym_reach/util/arabic_search.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('alef, ya and ta marbuta fold, and tashkeel is stripped', () {
    expect(normalizeArabic('أيرون'), normalizeArabic('ايرون'));
    expect(normalizeArabic('إبراهيم'), normalizeArabic('ابراهيم'));
    expect(normalizeArabic('آدم'), normalizeArabic('ادم'));
    expect(normalizeArabic('مصطفى'), normalizeArabic('مصطفي'));
    expect(normalizeArabic('حصة'), normalizeArabic('حصه'));
    expect(normalizeArabic('مُحَمَّد'), 'محمد');
    expect(arabicMatches('أيرون هاوس', 'ايرون'), isTrue);
    expect(arabicMatches('مدينة نصر', 'مدينه'), isTrue);
    expect(arabicMatches('أيرون هاوس', 'جيم'), isFalse);
  });

  test('the home search uses it, for gyms and for people', () async {
    final MockApiClient api = MockApiClient(latency: Duration.zero);
    await api.setActiveAccount('member@example.com', name: 'محمد');

    // Typed with a bare alef, stored with a hamza.
    final HomeFeed gym = await api.homeFeed(query: const GymQuery(search: 'ايرون'));
    expect(gym.gyms.any((g) => g.name.contains('أيرون')), isTrue);

    // A name with a ta marbuta typed as a ha.
    final HomeFeed person = await api.homeFeed(query: const GymQuery(search: 'ساره'));
    expect(person.searchCoaches, isNotEmpty);
  });
}
