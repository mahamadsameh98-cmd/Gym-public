// The full-screen ad opens on an interval, counted per account on the device.
// The rule is one setting, and it is checked here rather than in the screen.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/ad_reveal_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('the ad opens on the interval, not before it', () {
    expect(AdRevealStore.shouldReveal(opens: 1, interval: 3), isFalse);
    expect(AdRevealStore.shouldReveal(opens: 2, interval: 3), isFalse);
    expect(AdRevealStore.shouldReveal(opens: 3, interval: 3), isTrue);
    expect(AdRevealStore.shouldReveal(opens: 4, interval: 3), isFalse);
    expect(AdRevealStore.shouldReveal(opens: 6, interval: 3), isTrue);
    expect(AdRevealStore.shouldReveal(opens: 4, interval: 4), isTrue);
    expect(AdRevealStore.shouldReveal(opens: 3, interval: 0), isFalse,
        reason: 'a broken interval never shows an ad');
  });

  test('the count is per account and survives a restart', () async {
    final AdRevealStore store = AdRevealStore();
    expect(await store.interval(), AdRevealStore.defaultInterval);

    expect(await store.noteOpen('member-a'), isFalse);
    expect(await store.noteOpen('member-a'), isFalse);
    expect(await store.noteOpen('member-a'), isTrue);
    expect(await store.opens('member-a'), 3);

    // A second account starts its own count, not the first account's.
    expect(await store.opens('member-b'), 0);
    expect(await store.noteOpen('member-b'), isFalse);

    // A fresh store reading the same device keeps the count.
    final AdRevealStore again = AdRevealStore();
    expect(await again.opens('member-a'), 3);
    expect(await again.noteOpen('member-a'), isFalse);
  });

  test('the interval is a setting, and it is the one the count uses',
      () async {
    final AdRevealStore store = AdRevealStore();
    await store.setInterval(4);
    expect(await store.interval(), 4);
    for (int i = 1; i <= 3; i++) {
      expect(await store.noteOpen('member-a'), isFalse);
    }
    expect(await store.noteOpen('member-a'), isTrue);
  });

  test('an interval below one is refused', () async {
    final AdRevealStore store = AdRevealStore();
    await expectLater(store.setInterval(0), throwsArgumentError);
    expect(await store.interval(), AdRevealStore.defaultInterval);
  });

  test('a reset starts the count again', () async {
    final AdRevealStore store = AdRevealStore();
    await store.noteOpen('member-a');
    await store.reset('member-a');
    expect(await store.opens('member-a'), 0);
  });
}
