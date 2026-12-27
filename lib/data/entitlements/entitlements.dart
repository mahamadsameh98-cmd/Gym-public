/// What the member may open, answered in one place.
///
/// The app is free to browse and book, and the follow-up layer is premium. That
/// line is drawn here and nowhere else: a screen asks [Entitlements.allows] and
/// is refused, rather than the screen not existing. Moving a feature from free
/// to premium is then one flag on one enum, and no screen changes.
///
/// The entitlement is computed from a set of [Grant]s rather than from a single
/// "is premium" boolean, so a second way of earning the same access (a provider
/// subscription, a promotion, a trial) can be added without touching any screen.
library;

import '../demo_flags.dart';

/// One thing the member can open. [premium] is the side of the line it sits on.
enum Feature {
  gyms('الجيمات القريبة', premium: false),
  map('الخريطة', premium: false),
  search('البحث والفلاتر', premium: false),
  gymProfile('صفحة الجيم', premium: false),
  coachProfile('صفحة المدرب', premium: false),
  nutritionProfile('صفحة أخصائي التغذية', premium: false),
  offers('العروض', premium: false),
  // Subscribing to a gym is the paid line. A free account can find a gym and
  // open its page; the subscription itself needs premium.
  booking('الاشتراك في الجيم', premium: true),

  measurements('القياسات', premium: true),
  progress('الوزن والتقدّم', premium: true),
  trainingPlan('خطة التمرين', premium: true),
  setLogging('تسجيل المجموعات', premium: true),
  calories('حلقة السعرات', premium: true),
  meals('الوجبات', premium: true),
  reports('التقارير الشهرية', premium: true),
  chat('الرسايل', premium: true);

  const Feature(this.label, {required this.premium});

  /// How the feature is named to the member.
  final String label;
  final bool premium;
}

/// A reason the member has access to premium features.
///
/// `premium` is the app's own subscription. `providerSubscription` exists so
/// the open question, whether a provider subscription includes the premium
/// layer, can be answered by combining grants, without changing the check.
enum Grant { premium, providerSubscription }

/// Hands out a grant locally, for demo and preview builds.
///
/// In a real build the server decides what the member has paid for and the app
/// only reads it, so this exists on the mock and nowhere else.
abstract class GrantSource {
  Future<void> activateGrant(Grant grant);
}

/// The member's grants, and the one question the screens ask.
class Entitlements {
  const Entitlements(this.grants);

  /// The member with nothing paid for: browse, search and book.
  static const Entitlements free = Entitlements(<Grant>{});

  final Set<Grant> grants;

  /// Which grants open the premium layer.
  ///
  /// One line, deliberately: if a provider subscription should also open it,
  /// add [Grant.providerSubscription] here and every screen follows.
  static const Set<Grant> _premiumGrants = <Grant>{Grant.premium};

  bool get isPremium => grants.any(_premiumGrants.contains);

  /// The one question a screen asks. Free features are always allowed; a
  /// premium feature needs a grant that opens the layer, unless premium is
  /// switched off for this build, in which case nothing is refused.
  bool allows(Feature feature) =>
      !premiumGatesOn || !feature.premium || isPremium;

  /// The same question for a rule that holds even while the premium layer is
  /// switched off for the build: subscribing to a gym is the owner's line, not
  /// a switch a build flag can open.
  bool allowsEnforced(Feature feature) => !feature.premium || isPremium;

  /// The premium features this member cannot open yet, for a locked screen
  /// that says what paying would add.
  static List<Feature> get lockedWhenFree => premiumGatesOn
      ? Feature.values.where((Feature f) => f.premium).toList()
      : <Feature>[];
}
