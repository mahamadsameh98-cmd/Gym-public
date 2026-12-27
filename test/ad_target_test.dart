// Where an ad points, and what it plays.
//
// Every account's own page can be a target: a gym, a coach, a nutritionist, a
// supplement product, and a gym's plan or offer. An external link leaves the app
// and the card says so before it does.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/models/ad.dart';

void main() {
  test('only an external link leaves the app', () {
    for (final AdTarget t in <AdTarget>[
      AdTarget.gym,
      AdTarget.coach,
      AdTarget.nutritionist,
      AdTarget.supplement,
      AdTarget.plan,
      AdTarget.offer,
    ]) {
      expect(t.leavesApp, isFalse, reason: t.label);
    }
    expect(AdTarget.external.leavesApp, isTrue);
  });

  test('every target has a word the composer can show', () {
    for (final AdTarget t in AdTarget.values) {
      expect(t.label.trim().isNotEmpty, isTrue);
      expect(adTargetLabel(t).trim().isNotEmpty, isTrue);
    }
  });

  test('an ad can carry a video instead of a still', () {
    final SponsoredAd ad = SponsoredAd(
      id: 'a1',
      gymId: 'p-iron',
      gymName: 'أيرون هاوس',
      headline: 'عرض',
      offer: 'شهر بنص السعر',
      target: AdTarget.external,
      targetRef: 'https://example.com/offer',
      startsAt: DateTime(2026, 12, 1),
      endsAt: DateTime(2026, 12, 31),
      media: AdMedia.video,
      videoUrl: 'https://example.com/ad.mp4',
    );
    expect(ad.media, AdMedia.video);
    expect(ad.target.leavesApp, isTrue);
    expect(ad.videoUrl, 'https://example.com/ad.mp4');
  });
}
