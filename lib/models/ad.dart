import 'package:flutter/widgets.dart';

import '../theme/app_theme.dart';

/// Where a sponsored ad sends the member when he taps it.
///
/// The in-app targets are the pages an account owns: a gym, a coach, a
/// nutritionist, a supplement product, a gym's plan or a gym's offer. Any of
/// them can be the target of that account's own ad, and of a platform ad the
/// owner runs. [external] opens in the browser for someone advertising from
/// outside, straight away: no warning screen stands between the tap and the
/// page.
enum AdTarget { gym, coach, nutritionist, supplement, plan, offer, external }

/// What the ad plays in its slot.
enum AdMedia { image, video }

extension AdTargetInfo on AdTarget {
  /// True when tapping the card leaves the app for the browser.
  bool get leavesApp => this == AdTarget.external;

  /// The word the composer uses for this target.
  String get label {
    switch (this) {
      case AdTarget.gym:
        return 'صفحة جيم';
      case AdTarget.coach:
        return 'صفحة مدرب';
      case AdTarget.nutritionist:
        return 'صفحة أخصائي تغذية';
      case AdTarget.supplement:
        return 'منتج مكملات';
      case AdTarget.plan:
        return 'خطة في جيم';
      case AdTarget.offer:
        return 'عرض في جيم';
      case AdTarget.external:
        return 'رابط بره التطبيق';
    }
  }
}

/// A sponsored ad a gym paid to show.
///
/// The gym writes it (a headline, an offer line, a picture and where it points)
/// and the platform decides when it runs: the admin activates it for a period,
/// thirty days by default, and can end it early. A gym cannot put itself on the
/// home screen.
/// Where on the member home an ad runs. Each placement is priced separately
/// and has its own slot, so this is a field of the ad and not of the campaign.
enum AdPlacement { top, middle, end, popup }

extension AdPlacementInfo on AdPlacement {
  String get label {
    switch (this) {
      case AdPlacement.top:
        return 'أول الصفحة';
      case AdPlacement.middle:
        return 'نص الصفحة';
      case AdPlacement.end:
        return 'آخر الصفحة';
      case AdPlacement.popup:
        return 'بوب أب';
    }
  }
}

/// A place an ad can target: country, then region (governorate), then city.
///
/// Ids, not free text: the lists come from one seed file with Arabic and English
/// names plus ISO codes, and an ad can target any country, not only Egypt. An
/// empty list means the ad is not narrowed by place.
class GeoRef {
  const GeoRef({required this.countryId, this.regionId, this.cityId});

  final String countryId;
  final String? regionId;
  final String? cityId;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'countryId': countryId,
        if (regionId != null) 'regionId': regionId,
        if (cityId != null) 'cityId': cityId,
      };

  static GeoRef? fromJson(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final Object? country = raw['countryId'];
    if (country is! String || country.isEmpty) {
      return null;
    }
    return GeoRef(
      countryId: country,
      regionId: raw['regionId'] as String?,
      cityId: raw['cityId'] as String?,
    );
  }

  /// Whether this ad place covers a member who is in [member].
  bool covers(GeoRef? member) {
    if (member == null) {
      return true; // We do not know where he is: do not exclude him.
    }
    if (member.countryId != countryId) {
      return false;
    }
    if (regionId != null && member.regionId != regionId) {
      return false;
    }
    if (cityId != null && member.cityId != cityId) {
      return false;
    }
    return true;
  }
}

/// Who the ad is for. Every field is optional and an unset field does not
/// filter: an ad that says nothing about age is for every age.
class AdAudience {
  const AdAudience({
    this.sex,
    this.ageMin,
    this.ageMax,
    this.areas = const <GeoRef>[],
  });

  final String? sex; // 'male' | 'female' | null for both
  final int? ageMin;
  final int? ageMax;
  final List<GeoRef> areas;

  /// The shape stored on the ad document. An empty field is left out rather
  /// than written as null, so a document only says what the admin chose.
  Map<String, dynamic> toJson() => <String, dynamic>{
        if (sex != null) 'sex': sex,
        if (ageMin != null) 'ageMin': ageMin,
        if (ageMax != null) 'ageMax': ageMax,
        if (areas.isNotEmpty)
          'areas': areas.map((GeoRef a) => a.toJson()).toList(),
      };

  factory AdAudience.fromJson(Map<String, dynamic> j) => AdAudience(
        sex: j['sex'] as String?,
        ageMin: (j['ageMin'] as num?)?.toInt(),
        ageMax: (j['ageMax'] as num?)?.toInt(),
        areas: ((j['areas'] ?? const <dynamic>[]) as List<dynamic>)
            .map((dynamic e) => GeoRef.fromJson(e))
            .whereType<GeoRef>()
            .toList(),
      );

  bool matches({String? memberSex, int? memberAge, GeoRef? memberPlace}) {
    if (sex != null && memberSex != null && sex != memberSex) {
      return false;
    }
    if (memberAge != null) {
      if (ageMin != null && memberAge < ageMin!) {
        return false;
      }
      if (ageMax != null && memberAge > ageMax!) {
        return false;
      }
    }
    if (areas.isNotEmpty &&
        !areas.any((GeoRef a) => a.covers(memberPlace))) {
      return false;
    }
    return true;
  }
}

class SponsoredAd {
  const SponsoredAd({
    required this.id,
    required this.gymId,
    required this.gymName,
    required this.headline,
    required this.offer,
    required this.target,
    required this.targetRef,
    required this.startsAt,
    required this.endsAt,
    this.active = false,
    this.endedEarly = false,
    this.imageUrl = '',
    this.media = AdMedia.image,
    this.videoUrl = '',
    this.placement = AdPlacement.top,
    this.audience = const AdAudience(),
    this.budgetEgp = 0,
    this.impressionsCap = 0,
    this.spentEgp = 0,
    this.priceNew,
    this.priceOld,
    this.countdownEndsAt,
    this.countdownInHours = false,
    this.rotationSeconds = 5,
    this.links = const <String>[],
  });

  /// The same ad with some fields changed. Used where a screen or a store
  /// flips one thing, such as pausing, without rebuilding the record by hand.
  SponsoredAd copyWith({
    String? id,
    String? headline,
    String? offer,
    AdTarget? target,
    String? targetRef,
    DateTime? startsAt,
    DateTime? endsAt,
    bool? active,
    bool? endedEarly,
    String? imageUrl,
    AdMedia? media,
    String? videoUrl,
    AdPlacement? placement,
    AdAudience? audience,
    int? budgetEgp,
    int? impressionsCap,
    int? spentEgp,
    int? priceNew,
    int? priceOld,
    DateTime? countdownEndsAt,
    bool? countdownInHours,
    int? rotationSeconds,
    List<String>? links,
  }) =>
      SponsoredAd(
        id: id ?? this.id,
        gymId: gymId,
        gymName: gymName,
        headline: headline ?? this.headline,
        offer: offer ?? this.offer,
        target: target ?? this.target,
        targetRef: targetRef ?? this.targetRef,
        startsAt: startsAt ?? this.startsAt,
        endsAt: endsAt ?? this.endsAt,
        active: active ?? this.active,
        endedEarly: endedEarly ?? this.endedEarly,
        imageUrl: imageUrl ?? this.imageUrl,
        media: media ?? this.media,
        videoUrl: videoUrl ?? this.videoUrl,
        placement: placement ?? this.placement,
        audience: audience ?? this.audience,
        budgetEgp: budgetEgp ?? this.budgetEgp,
        impressionsCap: impressionsCap ?? this.impressionsCap,
        spentEgp: spentEgp ?? this.spentEgp,
        priceNew: priceNew ?? this.priceNew,
        priceOld: priceOld ?? this.priceOld,
        countdownEndsAt: countdownEndsAt ?? this.countdownEndsAt,
        countdownInHours: countdownInHours ?? this.countdownInHours,
        rotationSeconds: rotationSeconds ?? this.rotationSeconds,
        links: links ?? this.links,
      );

  final String id;
  final String gymId;
  final String gymName;

  /// The line that carries the ad, e.g. "أسبوع مجاني لأول 20 مشترك".
  final String headline;

  /// The smaller line under it, the gym's own words about the offer.
  final String offer;

  final AdTarget target;

  /// Whether the slot shows a still picture or a video.
  final AdMedia media;

  /// The video, played on its own when [media] is a video. It starts with
  /// sound, and a speaker control on the card mutes it and brings it back.
  final String videoUrl;

  /// A gym id, a coach id, or a URL, depending on [target].
  final String targetRef;

  /// The period the platform sold. [endsAt] is exclusive; a screen prints the
  /// last usable day.
  final DateTime startsAt;
  final DateTime endsAt;

  /// Whether the platform has switched it on.
  final bool active;

  /// The platform stopped it before its period ran out.
  final bool endedEarly;

  /// Empty means the card draws the gym's own mark instead of a photo.
  final String imageUrl;

  /// Which slot it runs in. Priced per placement, so it is a field of the ad.
  final AdPlacement placement;

  /// Who it is for. Unset fields do not filter.
  final AdAudience audience;

  /// What the advertiser bought, and how much of it is gone. Impressions are
  /// counted per member per day in their own documents; [spentEgp] is the
  /// advertiser's own counter and the client only reads it.
  final int budgetEgp;
  final int impressionsCap;
  final int spentEgp;

  /// Optional price pair the advertiser writes himself: the new price with the
  /// old one struck through beside it.
  final int? priceNew;
  final int? priceOld;

  /// Optional countdown on the ad itself, in days or in hours.
  final DateTime? countdownEndsAt;
  final bool countdownInHours;

  /// How long the card holds its slot when more than one ad is live there.
  final int rotationSeconds;

  /// Links inside the ad. The first one is the call to action's target when
  /// there is no owner to open.
  final List<String> links;

  bool get hasBudgetLeft => impressionsCap <= 0 || spentEgp < impressionsCap;

  /// Whether this ad should be shown to a member right now.
  bool showTo({
    required DateTime now,
    String? memberSex,
    int? memberAge,
    GeoRef? memberPlace,
  }) =>
      isLiveAt(now) &&
      hasBudgetLeft &&
      audience.matches(
          memberSex: memberSex, memberAge: memberAge, memberPlace: memberPlace);

  /// Running right now: on, inside its period, and not ended early.
  bool isLiveAt(DateTime now) =>
      active && !endedEarly && !now.isBefore(startsAt) && now.isBefore(endsAt);

  /// The last day it can run.
  DateTime get lastDay => endsAt.subtract(const Duration(days: 1));

  /// What tapping it opens, in the shell's terms.
  AdTap get tap => AdTap(target: target, ref: targetRef);
}

/// What a tap on an ad does, resolved once so the card does not decide.
class AdTap {
  const AdTap({required this.target, required this.ref});

  final AdTarget target;
  final String ref;

  bool get isExternal => target == AdTarget.external;

  /// Only http(s) links leave the app; anything else is treated as an internal
  /// reference rather than handed to the launcher.
  bool get isSafeUrl {
    final Uri? uri = Uri.tryParse(ref);
    return uri != null && (uri.scheme == 'http' || uri.scheme == 'https');
  }
}

/// The label the admin screen prints for where the ad points.
String adTargetLabel(AdTarget target) {
  switch (target) {
    case AdTarget.gym:
      return 'صفحة الجيم';
    case AdTarget.coach:
      return 'صفحة المدرب';
    case AdTarget.nutritionist:
      return 'صفحة أخصائي التغذية';
    case AdTarget.supplement:
      return 'منتج مكملات';
    case AdTarget.plan:
      return 'خطة في الجيم';
    case AdTarget.offer:
      return 'عرض في الجيم';
    case AdTarget.external:
      return 'لينك خارجي';
  }
}

/// Whether the ad should be shown as live, for a card that has to decide.
bool adIsLive(SponsoredAd ad, {DateTime? now}) =>
    ad.isLiveAt(now ?? DateTime.now());

/// The ad's own mark when there is no photo: the first letter of the gym on a
/// gradient, the same shape the gym tiles use.
class AdMark extends StatelessWidget {
  const AdMark(
      {super.key,
      required this.name,
      required this.size,
      required this.colors});

  final String name;
  final double size;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: AppRadius.cardAll,
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Text(
        name.trim().isEmpty
            ? '؟'
            : String.fromCharCode(name.trim().runes.first),
        style: TextStyle(
          color: const Color(0xFFFFFFFF),
          fontSize: size * 0.42,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
