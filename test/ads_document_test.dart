// The ad document is the contract between the admin screen and the member's
// home. A field lost in the round trip is an ad that renders wrong, so the
// mapping is pinned here rather than discovered on a phone.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/ads/ads_repository.dart';
import 'package:gym_reach/models/ad.dart';

SponsoredAd _ad() => SponsoredAd(
      id: 'AD-9',
      gymId: 'iron-house',
      gymName: 'أيرون هاوس',
      headline: 'خصم 20%',
      offer: 'العرض لآخر الشهر.',
      target: AdTarget.gym,
      targetRef: 'iron-house',
      startsAt: DateTime(2026, 12, 1),
      endsAt: DateTime(2026, 12, 31),
      active: true,
      placement: AdPlacement.popup,
      media: AdMedia.video,
      videoUrl: 'https://example.test/ad.mp4',
      priceNew: 2000,
      priceOld: 2400,
      countdownEndsAt: DateTime(2026, 12, 20, 18),
      countdownInHours: true,
      rotationSeconds: 7,
      budgetEgp: 50000,
      impressionsCap: 100000,
      links: <String>['https://example.test/offer'],
      audience: const AdAudience(
        sex: 'female',
        ageMin: 20,
        ageMax: 35,
        areas: <GeoRef>[
          GeoRef(countryId: 'eg', regionId: 'cairo', cityId: 'cairo-maadi'),
        ],
      ),
    );

void main() {
  test('an ad survives the trip to a document and back', () {
    final SponsoredAd before = _ad();
    final SponsoredAd after = adFromMap(before.id, adToMap(before));

    expect(after.id, before.id);
    expect(after.headline, before.headline);
    expect(after.placement, AdPlacement.popup);
    expect(after.media, AdMedia.video);
    expect(after.videoUrl, before.videoUrl);
    expect(after.priceNew, 2000);
    expect(after.priceOld, 2400);
    expect(after.countdownEndsAt, DateTime(2026, 12, 20, 18));
    expect(after.countdownInHours, isTrue);
    expect(after.rotationSeconds, 7);
    expect(after.budgetEgp, 50000);
    expect(after.links, <String>['https://example.test/offer']);
    expect(after.audience.sex, 'female');
    expect(after.audience.ageMin, 20);
    expect(after.audience.ageMax, 35);
    expect(after.audience.areas.single.cityId, 'cairo-maadi');
    // The stored period is the same instant, to the second.
    expect(after.startsAt.toUtc().difference(before.startsAt.toUtc()).inSeconds,
        0);
  });

  test('a document written by an older build still reads', () {
    final SponsoredAd old = adFromMap('AD-1', <String, dynamic>{
      'headline': 'عرض',
      'offer': 'وصف',
      'active': true,
      'startsAt': DateTime(2026, 1, 1),
      'endsAt': DateTime(2026, 2, 1),
    });
    expect(old.headline, 'عرض');
    expect(old.placement, AdPlacement.top);
    expect(old.rotationSeconds, 5);
    expect(old.priceNew, isNull);
    expect(old.audience.areas, isEmpty);
  });

  test('an impression is one per ad, per member, per day', () {
    final DateTime at = DateTime(2026, 12, 16, 1, 30);
    expect(AdsRepository.dayKey(at), '2026-12-16');
    expect(
        AdsRepository.impressionId(adId: 'AD-1', uid: 'u1', at: at),
        'AD-1_u1_2026-12-16');
    // A second open the same day lands on the same document, which the rules
    // refuse to update: that is what stops a double count.
    expect(
        AdsRepository.impressionId(
            adId: 'AD-1', uid: 'u1', at: at.add(const Duration(hours: 9))),
        'AD-1_u1_2026-12-16');
    expect(
        AdsRepository.impressionId(
            adId: 'AD-1', uid: 'u1', at: at.add(const Duration(days: 1))),
        'AD-1_u1_2026-12-17');
  });
}
