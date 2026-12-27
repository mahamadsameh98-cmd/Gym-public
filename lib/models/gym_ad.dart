import 'ad.dart';

/// An ad a gym runs on its own page.
///
/// This is the gym's content, not the platform's: it lives on the gym's page
/// and nowhere else, and the platform's own carousel never carries it. The
/// sponsored slot the platform owner writes is a different record ([SponsoredAd])
/// with a different owner, which is why the two are not one type.
class GymAd {
  const GymAd({
    required this.id,
    required this.gymId,
    required this.headline,
    this.body = '',
    this.media = AdMedia.image,
    this.mediaUrl = '',
    this.linkKind = GymAdLink.page,
    this.linkRef = '',
    this.running = true,
  });

  final String id;
  final String gymId;

  /// The line that carries the ad, e.g. «أسبوع مجاني لأول 20 مشترك».
  final String headline;

  /// The gym's own smaller line under it.
  final String body;

  final AdMedia media;

  /// The picture or the video the ad plays. Empty means the ad shows its words
  /// on the gym's colour, which is a real state and not a broken one.
  final String mediaUrl;

  /// Where a tap goes: a page inside the app, or a link outside it.
  final GymAdLink linkKind;

  /// The in-app page id, or the external address.
  final String linkRef;

  /// Switched off keeps the ad in the list and off the page.
  final bool running;

  GymAd copyWith({
    String? headline,
    String? body,
    AdMedia? media,
    String? mediaUrl,
    GymAdLink? linkKind,
    String? linkRef,
    bool? running,
  }) =>
      GymAd(
        id: id,
        gymId: gymId,
        headline: headline ?? this.headline,
        body: body ?? this.body,
        media: media ?? this.media,
        mediaUrl: mediaUrl ?? this.mediaUrl,
        linkKind: linkKind ?? this.linkKind,
        linkRef: linkRef ?? this.linkRef,
        running: running ?? this.running,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'gymId': gymId,
        'headline': headline,
        'body': body,
        'media': media.name,
        'mediaUrl': mediaUrl,
        'linkKind': linkKind.name,
        'linkRef': linkRef,
        'running': running,
      };

  static GymAd? fromJson(Map<String, dynamic> json) {
    final Object? id = json['id'];
    final Object? gymId = json['gymId'];
    final Object? headline = json['headline'];
    if (id is! String || gymId is! String || headline is! String) {
      return null;
    }
    return GymAd(
      id: id,
      gymId: gymId,
      headline: headline,
      body: json['body'] is String ? json['body'] as String : '',
      media: AdMedia.values.firstWhere(
        (AdMedia m) => m.name == json['media'],
        orElse: () => AdMedia.image,
      ),
      mediaUrl: json['mediaUrl'] is String ? json['mediaUrl'] as String : '',
      linkKind: GymAdLink.values.firstWhere(
        (GymAdLink k) => k.name == json['linkKind'],
        orElse: () => GymAdLink.page,
      ),
      linkRef: json['linkRef'] is String ? json['linkRef'] as String : '',
      running: json['running'] is bool ? json['running'] as bool : true,
    );
  }
}

/// Where a tap on the gym's own ad goes.
enum GymAdLink { page, external }
