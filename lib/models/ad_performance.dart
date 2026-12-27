import '../../models/ad.dart';

/// What one ad actually did, and what that means in a sentence.
///
/// Every number here is a count of documents in the database: one document per
/// member per ad per day for a view, and the same for a tap. Nothing is
/// estimated, nothing is seeded, and an ad nobody has seen reads as zero
/// rather than as a blank.
class AdPerformance {
  const AdPerformance({
    required this.ad,
    required this.impressions,
    required this.taps,
    this.firstAt,
    this.lastAt,
    this.tooFewViews = defaultTooFewViews,
  });

  final SponsoredAd ad;
  final int impressions;
  final int taps;

  /// The first and last moment it was seen, so the numbers have a period
  /// rather than floating free.
  final DateTime? firstAt;
  final DateTime? lastAt;

  String get adId => ad.id;

  /// Taps as a whole percentage of views. Null when nobody has seen it yet:
  /// a rate out of nothing is not zero, it is unknown.
  int? get ctrPercent =>
      impressions == 0 ? null : ((taps * 100) / impressions).round();

  /// What is left of the impression budget, or null when the advertiser did
  /// not set a cap.
  int? get impressionsLeft {
    final int cap = ad.impressionsCap;
    if (cap <= 0) {
      return null;
    }
    final int left = cap - ad.spentEgp;
    return left < 0 ? 0 : left;
  }

  bool get hasBudgetCap => ad.impressionsCap > 0;

  /// Whether the ad is still running now.
  bool get liveNow => ad.isLiveAt(DateTime.now());

  /// The period the numbers cover, in the words a person reads.
  String get periodLabel {
    final DateTime? from = firstAt;
    final DateTime? to = lastAt;
    if (from == null || to == null) {
      return '';
    }
    String day(DateTime d) => '${d.day} ${_months[d.month - 1]}';
    return day(from) == day(to) ? day(from) : '${day(from)} — ${day(to)}';
  }

  /// One sentence, in Arabic, saying whether the ad is working. This is the
  /// whole point of the screen: the advertiser should not have to read a chart
  /// to find out that nobody tapped.
  /// Below this many views nothing can be concluded, and the copy says so
  /// rather than describing a pattern that is not there yet. It is a field as
  /// well as a default so the threshold can be exercised at a small number
  /// without inventing a crowd of members to cross it.
  static const int defaultTooFewViews = 30;
  final int tooFewViews;

  /// True while the numbers are too thin to say anything about how the ad is
  /// doing.
  bool get tooEarly => impressions > 0 && impressions < tooFewViews;

  String get verdict {
    final String seen = impressions == 0
        ? ''
        : 'شاهده $impressions حد';
    if (impressions == 0) {
      return liveNow
          ? 'الإعلان شغال ولسه محدش شاهده. لو فضل كده يوم، راجع مكان ظهوره.'
          : 'الإعلان خلص ومحدش شاهده.';
    }
    // Two views and no taps is not a verdict: it is a number that has not
    // happened yet.
    if (tooEarly) {
      return '$seen بس، والرقم لسه صغير ومينفعش نحكم عليه. سيبه يشتغل.';
    }
    if (taps == 0) {
      return '$seen ومحدش داس عليه. '
          'يعني الناس شافته وعدّت. جرّب عرض أوضح أو صورة تبان.';
    }
    final int ctr = ctrPercent ?? 0;
    if (ctr >= 3) {
      return '$seen وداس عليه $taps. الإعلان شغال كويس.';
    }
    if (ctr >= 1) {
      return '$seen وداس عليه $taps. الإعلان شغال، بس ممكن يبقى أحسن.';
    }
    return '$seen وداس عليه $taps بس. النسبة قليلة، فالإعلان محتاج تعديل.';
  }

  static const List<String> _months = <String>[
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];
}

/// Every ad of one advertiser, and the same numbers added up.
class AdPortfolio {
  const AdPortfolio({required this.rows});

  final List<AdPerformance> rows;

  int get impressions =>
      rows.fold(0, (int sum, AdPerformance r) => sum + r.impressions);

  int get taps => rows.fold(0, (int sum, AdPerformance r) => sum + r.taps);

  int? get ctrPercent =>
      impressions == 0 ? null : ((taps * 100) / impressions).round();

  bool get isEmpty => rows.isEmpty;

  /// The ad doing best, by taps and then by views: the one to copy.
  AdPerformance? get best {
    if (rows.isEmpty) {
      return null;
    }
    final List<AdPerformance> sorted = <AdPerformance>[...rows]..sort(
        (AdPerformance a, AdPerformance b) => b.taps == a.taps
            ? b.impressions.compareTo(a.impressions)
            : b.taps.compareTo(a.taps));
    return sorted.first;
  }

  /// The window the whole set covers: the earliest first view to the latest
  /// last one, across every ad. A set's period is not one ad's period.
  String get periodLabel {
    DateTime? from;
    DateTime? to;
    for (final AdPerformance r in rows) {
      final DateTime? f = r.firstAt;
      final DateTime? l = r.lastAt;
      if (f != null && (from == null || f.isBefore(from))) {
        from = f;
      }
      if (l != null && (to == null || l.isAfter(to))) {
        to = l;
      }
    }
    if (from == null || to == null) {
      return '';
    }
    String day(DateTime d) => '${d.day} ${AdPerformance._months[d.month - 1]}';
    return day(from) == day(to) ? day(from) : '${day(from)} — ${day(to)}';
  }

  /// One sentence for the whole set, in the same plain voice as one ad's.
  String get verdict {
    if (rows.isEmpty) {
      return 'مفيش إعلانات لسه.';
    }
    if (impressions == 0) {
      return 'إعلاناتك لسه محدش شافها.';
    }
    if (taps == 0) {
      return 'إعلاناتك اتشافت $impressions مرة ومحدش داس عليها.';
    }
    return 'إعلاناتك اتشافت $impressions مرة وداس عليها $taps.';
  }
}
