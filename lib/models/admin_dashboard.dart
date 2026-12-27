/// What the admin is looking at: who applied, who is paying, who is switched
/// on, and what sits in the promoted slot on the member's home.
library;

enum ProviderKind { gym, coach, nutritionist, supplements }

extension ProviderKindInfo on ProviderKind {
  String get label {
    switch (this) {
      case ProviderKind.gym:
        return 'جيم';
      case ProviderKind.coach:
        return 'مدرب';
      case ProviderKind.nutritionist:
        return 'أخصائي تغذية';
      case ProviderKind.supplements:
        return 'مكملات';
    }
  }
}

/// A provider waiting for the admin to read their papers. Nothing about them
/// is visible to members until this is approved.
class ProviderApplication {
  const ProviderApplication({
    required this.id,
    required this.name,
    required this.kind,
    required this.area,
    required this.submitted,
    required this.certificates,
    this.phone = '',
    this.lat,
    this.lng,
    this.answers = const <String, String>{},
  });

  final String id;
  final String name;
  final ProviderKind kind;
  final String area;

  /// The number the applicant registered with. A provider registers an email
  /// and a number; the number is how the platform reaches them when a
  /// dashboard is not enough.
  final String phone;

  /// The branch pin the gym itself confirmed when it applied. Null means the
  /// gym has not given one, and discovery treats it as unlocated rather than
  /// guessing a position for it.
  final double? lat;
  final double? lng;

  bool get hasPin => lat != null && lng != null;

  /// "من 3 أيام".
  final String submitted;

  /// What the applicant uploaded, in the words the reviewer sees.
  final List<String> certificates;

  /// The answers to the questions his own kind is asked, keyed by the field
  /// key in ApplicationFields. A gym's answers are not a trainer's, and the
  /// queue shows each applicant the questions he was actually asked.
  final Map<String, String> answers;
}

/// A provider the admin has already let in: their subscription state, and
/// whether they are switched on right now.
class ManagedProvider {
  const ManagedProvider({
    required this.id,
    required this.name,
    required this.kind,
    required this.subscription,
    required this.daysLeft,
    required this.active,
    this.email = '',
    this.phone = '',
    this.since,
    this.grants = const <String>{},
    this.dashboardId,
    this.freeUntil,
    this.freeOpenEnded = false,
  });

  final String id;
  final String name;
  final ProviderKind kind;

  /// The address the provider registered with. Empty when we do not have one;
  /// it is never filled in with a guess.
  final String email;

  /// The number the provider registered with. The owner finds a provider by
  /// it, so a provider without one is a provider he cannot look up.
  final String phone;

  /// When the subscription started.
  final DateTime? since;

  /// The grant keys switched on right now, from [grantsFor].
  final Set<String> grants;

  /// The account id this provider's own dashboard is opened by, when it is not
  /// the same as [id]. The owner's switches live on the managed record; the
  /// provider works in an account with its own id. Null means the two are the
  /// same and [id] is the dashboard's key.
  final String? dashboardId;

  /// The key to open this provider's own screens with.
  String get accountId => dashboardId ?? id;

  /// A free period the platform opened for this provider: access without
  /// payment, with its own end date. It is a real state, not a zero discount,
  /// and the access checks read it the same way they read a paid subscription.
  final DateTime? freeUntil;

  /// The same free period, open-ended: it does not end. Stored as itself
  /// rather than as a very distant date.
  final bool freeOpenEnded;

  bool get freePeriodRunning =>
      freeOpenEnded || (freeUntil != null && freeUntil!.isAfter(DateTime.now()));

  /// Whether the provider is paid up right now, either by its own subscription
  /// or by a free period the platform opened.
  bool get covered => daysLeft > 0 || freePeriodRunning;

  bool grantOn(String key) => grants.contains(key);

  /// "شهري" or "3 شهور".
  final String subscription;

  /// Days left on the paid period. Negative means it has run out.
  final int daysLeft;
  final bool active;

  bool get expiring => active && daysLeft <= 10;
}

/// One entry in the promoted slot at the top of the member's home. The admin
/// decides who sits there; the provider cannot buy it themselves.
class PromotedEntry {
  const PromotedEntry({
    required this.id,
    required this.providerId,
    required this.name,
    required this.kind,
    required this.promoted,
  });

  final String id;

  /// The provider's own id, which is what a member's tap has to open. The row
  /// id above is this panel's; using it as a destination opened nothing.
  final String providerId;
  final String name;
  final ProviderKind kind;
  final bool promoted;
}

/// The platform from the inside.
class AdminDashboard {
  const AdminDashboard({
    required this.applications,
    required this.providers,
    required this.promoted,
  });

  /// The review queue, oldest first.
  final List<ProviderApplication> applications;
  final List<ManagedProvider> providers;
  final List<PromotedEntry> promoted;

  int get activeProviders =>
      providers.where((ManagedProvider p) => p.active).length;

  int get pendingCount => applications.length;

  int get expiringCount =>
      providers.where((ManagedProvider p) => p.expiring).length;
}

/// Whether an invited provider has signed in yet.
enum InviteStatus { pending, accepted }

extension InviteStatusLabel on InviteStatus {
  String get label {
    switch (this) {
      case InviteStatus.pending:
        return 'مستنية';
      case InviteStatus.accepted:
        return 'دخلت';
    }
  }
}

/// An account the admin created and invited. The address is the account: the
/// provider signs up or signs in with it and lands on their own dashboard, not
/// on the member app.
class ProviderInvite {
  const ProviderInvite({
    required this.id,
    required this.name,
    required this.email,
    required this.kind,
    required this.placement,
    required this.status,
    required this.providerId,
    this.phone = '',
  });

  final String id;
  final String name;
  final String email;

  /// The number the provider registered with. Empty only on an invite made
  /// before the number became mandatory.
  final String phone;
  final ProviderKind kind;

  /// The branch a gym or coach works from, or the plan a nutritionist is
  /// attached to. Empty when the kind has neither.
  final String placement;
  final InviteStatus status;

  /// The provider account this address opens. An invite makes the account, so
  /// it exists before the person has signed in even once.
  final String providerId;
}

/// One switch the owner can flip for a provider, named for what it opens.
class ProviderGrant {
  const ProviderGrant(this.key, this.label);

  final String key;
  final String label;
}

/// The capabilities a gym, a coach and a nutritionist all share.
///
/// One set, defined once, so the three types cannot drift into three different
/// meanings of "offers" or forget that a provider sets its own photo.
const List<ProviderGrant> sharedGrants = <ProviderGrant>[
  ProviderGrant('photo', 'صورة البروفايل'),
  ProviderGrant('offers', 'كتابة العروض'),
  ProviderGrant('prices', 'الأسعار'),
  ProviderGrant('duration', 'مدة العرض'),
  ProviderGrant('expiring', 'متابعة اللي قرب يخلص'),
];

/// What each kind of provider can be given. A gym is not a coach, so the list
/// is per kind rather than one list with irrelevant switches in it.
List<ProviderGrant> grantsFor(ProviderKind kind) {
  switch (kind) {
    case ProviderKind.gym:
      // No ads switch here: a gym cannot write a sponsored platform ad, so a
      // switch labelled that would promise something the product refuses.
      return const <ProviderGrant>[
        ...sharedGrants,
        ProviderGrant('amenities', 'المرافق'),
        ProviderGrant('hours', 'مواعيد العمل'),
        ProviderGrant('stats', 'الإحصائيات والإيراد'),
        ProviderGrant('branches', 'إدارة الفروع'),
        ProviderGrant('community', 'المجتمع'),
      ];
    case ProviderKind.coach:
      return const <ProviderGrant>[
        ...sharedGrants,
        ProviderGrant('sessions', 'الحصص'),
        ProviderGrant('availability', 'المواعيد'),
        ProviderGrant('community', 'المجتمع'),
      ];
    case ProviderKind.nutritionist:
      return const <ProviderGrant>[
        ...sharedGrants,
        ProviderGrant('plans', 'الخطط'),
        ProviderGrant('followup', 'المتابعة'),
        ProviderGrant('community', 'المجتمع'),
      ];
    case ProviderKind.supplements:
      // No catalogue and no orders: there is no store behind this type, so a
      // switch for products or orders would grant nothing. What it does have
      // is its page, its photo, its ads and its community.
      return const <ProviderGrant>[
        ProviderGrant('photo', 'صورة البروفايل'),
        ProviderGrant('offers', 'كتابة العروض'),
        ProviderGrant('prices', 'الأسعار'),
        ProviderGrant('duration', 'مدة العرض'),
        ProviderGrant('community', 'المجتمع'),
      ];
  }
}

/// One branch as the owner sees it from a gym's page.
class BranchStatus {
  const BranchStatus({
    required this.id,
    required this.name,
    required this.area,
    required this.open,
    required this.activeBookings,
    required this.activeMemberships,
  });

  final String id;
  final String name;
  final String area;
  final bool open;

  /// What closing it would strand. Shown before the owner confirms; nothing is
  /// cancelled, transferred or refunded automatically.
  final int activeBookings;
  final int activeMemberships;

  bool get hasLiveCommitments => activeBookings > 0 || activeMemberships > 0;
}

/// Everything about one provider, for the page the owner opens from the list.
class ProviderDetail {
  const ProviderDetail({required this.provider, required this.branches});

  final ManagedProvider provider;

  /// Empty for anyone who is not a gym.
  final List<BranchStatus> branches;
}
