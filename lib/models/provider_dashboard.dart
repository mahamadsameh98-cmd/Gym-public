import 'admin_dashboard.dart';
import 'dashboard.dart';

/// Where one subscribed member stands in the follow-up, seen from the
/// provider's side. The provider moves a member forward; the member can only
/// fill what the provider has opened.
enum FollowUpStage {
  /// Subscribed, but the provider has not opened the intake yet.
  intakeClosed,

  /// The intake is open and the member has not finished it.
  intakeOpen,

  /// The intake is done and this week's plan has not been written.
  planDue,

  /// The plan is written and sent; the member sees it read-only.
  planSent,

  /// This week's measurements are still missing.
  measurementsDue,
}

extension FollowUpStageInfo on FollowUpStage {
  String get label {
    switch (this) {
      case FollowUpStage.intakeClosed:
        return 'الاستمارة مقفولة';
      case FollowUpStage.intakeOpen:
        return 'مستنية الاستمارة';
      case FollowUpStage.planDue:
        return 'الخطة مستنية';
      case FollowUpStage.planSent:
        return 'الخطة متبعتة';
      case FollowUpStage.measurementsDue:
        return 'القياسات مستنية';
    }
  }

  /// The chip on the member list. The direction is in the words, not only in
  /// the colour: an emerald chip is work on the provider, a quiet one is work
  /// the member still owes. Each chip is one state, never a message preview.
  String get chip {
    switch (this) {
      case FollowUpStage.intakeClosed:
        return 'عليك: الاستمارة';
      case FollowUpStage.intakeOpen:
        return 'الاستمارة مع العضو';
      case FollowUpStage.planDue:
        return 'عليك: الخطة';
      case FollowUpStage.planSent:
        return 'اتبعتله الخطة';
      case FollowUpStage.measurementsDue:
        return 'القياسات مع العضو';
    }
  }

  /// The one thing the provider does next for this member.
  String get action {
    switch (this) {
      case FollowUpStage.intakeClosed:
        return 'افتح الاستمارة';
      case FollowUpStage.intakeOpen:
        return 'شوف الاستمارة';
      case FollowUpStage.planDue:
        return 'اكتب خطة الأسبوع';
      case FollowUpStage.planSent:
        return 'شوف الخطة';
      case FollowUpStage.measurementsDue:
        return 'راجع القياسات';
    }
  }

  /// Whether the member is the one holding the work up.
  bool get waitingOnMember =>
      this == FollowUpStage.intakeOpen || this == FollowUpStage.measurementsDue;
}

/// One session on the provider's day.
class ProviderSession {
  const ProviderSession({
    required this.memberName,
    required this.time,
    required this.kind,
    required this.place,
    this.done = false,
  });

  final String memberName;
  final String time;

  /// "حصة فردية", "متابعة وزن".
  final String kind;
  final String place;
  final bool done;
}

/// A member who pays this provider a subscription. That subscription is the
/// permission boundary for everything nutrition: no subscription, no intake,
/// no plan, no measurements.
class FollowUpMember {
  const FollowUpMember({
    required this.id,
    required this.name,
    required this.subscription,
    required this.since,
    required this.stage,
    this.week,
    this.endsAt,
    this.heightCm,
    this.weightKg,
    this.phone = '',
  });

  final String id;
  final String name;

  /// "شهري" or "3 شهور".
  final String subscription;

  /// "من 12 نوفمبر".
  final String since;
  final FollowUpStage stage;

  /// "الأسبوع 3 من 8", when the subscription has a length.
  final String? week;

  /// When the subscription ends, so the gym can see who is about to run out.
  final DateTime? endsAt;

  /// What the member registered with, shown on his record.
  final int? heightCm;
  final double? weightKg;
  final String phone;

  /// Days left, counted from today. Null when the record has no end date.
  int? daysLeft({DateTime? now}) {
    final DateTime? end = endsAt;
    if (end == null) {
      return null;
    }
    final DateTime today = now ?? DateTime.now();
    return end.difference(DateTime(today.year, today.month, today.day)).inDays;
  }
}

/// A provider's day and month: money, the people they are responsible for,
/// and what is waiting on whom.
class ProviderDashboard {
  const ProviderDashboard({
    required this.providerId,
    required this.providerName,
    required this.kind,
    required this.verified,
    required this.activeClients,
    required this.todayCount,
    required this.actionCount,
    required this.today,
    required this.members,
    required this.alerts,
    this.grants = const <String>{},
  });

  final String providerId;
  final String providerName;

  /// Which kind of provider this account is. A gym is not a coach: the words on
  /// its dashboard come from here, not from the person's specialty.
  final ProviderKind kind;

  /// The owner's switches for this provider, so its own screens can ask about
  /// offers, prices and a duration without a second read.
  final Set<String> grants;

  bool grantOn(String key) => grants.contains(key);

  /// The admin checked the papers before this account was enabled.
  final bool verified;

  /// Members with a live subscription.
  final int activeClients;

  /// Coach: sessions booked today. Nutritionist: intake forms the members
  /// submitted this week.
  final int todayCount;

  /// Things waiting on the provider right now.
  final int actionCount;

  final List<ProviderSession> today;

  /// The subscribed members, in the order the provider should look at them.
  /// Empty for a coach, who works from sessions instead of a follow-up list.
  final List<FollowUpMember> members;
  final List<DashboardAlert> alerts;

  bool get isNutrition => kind == ProviderKind.nutritionist;

  bool get isGym => kind == ProviderKind.gym;

  bool get isSupplements => kind == ProviderKind.supplements;

  /// What the middle figure counts, in this kind's own words. A supplement
  /// company has no sessions, so it can never be given a session label: the
  /// figure is drawn from the kind, not from one shared set of words.
  String get todayFigureLabel {
    switch (kind) {
      case ProviderKind.gym:
        return 'دخول النهاردة';
      // A coach has no sessions to count any more: appointments are gone, so
      // the figure would be one nobody gave. His row opens on his clients.
      case ProviderKind.coach:
        return 'عميل نشط';
      case ProviderKind.nutritionist:
        return 'سجلوا قياسات الأسبوع';
      // A supplements provider has no orders to count: the store is gone, so
      // this figure is not drawn for him at all, and the word for it is his
      // clients rather than a number of orders nobody placed.
      case ProviderKind.supplements:
        return 'عميل نشط';
    }
  }

  /// What the last figure counts: the thing this kind waits on.
  String get waitingFigureLabel {
    switch (kind) {
      case ProviderKind.gym:
        return 'محتاجين تجديد';
      case ProviderKind.coach:
        return 'محتاج انتباهك';
      case ProviderKind.nutritionist:
        return 'لسه ما سجلوش';
      case ProviderKind.supplements:
        return 'محتاج انتباهك';
    }
  }

  /// The people the first figure counts, in the form the number needs: one
  /// client is «عميل نشط», two or more are «عملاء نشطين».
  String peopleFigureLabel(int count) {
    final bool one = count == 1;
    switch (kind) {
      case ProviderKind.gym:
        return one ? 'عضو نشط' : 'أعضاء نشطين';
      case ProviderKind.coach:
        return one ? 'عميل نشط' : 'عملاء نشطين';
      case ProviderKind.nutritionist:
        return one ? 'مشترك نشط' : 'مشتركين نشطين';
      case ProviderKind.supplements:
        return one ? 'عميل نشط' : 'عملاء نشطين';
    }
  }

  /// Whether there is a real payment record for the earnings block to show.
  ///
  /// Nothing in this build writes one: the payment service is a stand-in and
  /// the platform has no collections table yet. Until something real exists
  /// the block is not drawn, because an empty block with a title on it reads
  /// as a feature that is broken rather than one that is waiting.
  bool get hasRevenueRecord => false;

  /// What the revenue block is allowed to say this kind earns from. A
  /// supplement company is not paid in bookings, and a gym is not paid in
  /// orders, so the sentence is the kind's own rather than one shared line.
  String get revenueNote {
    switch (kind) {
      case ProviderKind.gym:
        return 'مفيش سجل تحصيل فعلي متاح هنا. الإيراد مش بيتحسب من الاشتراكات أو الدفع التجريبي.';
      case ProviderKind.coach:
        return 'مفيش سجل تحصيل فعلي متاح هنا. الإيراد مش بيتحسب من الحصص أو الدفع التجريبي.';
      case ProviderKind.nutritionist:
        return 'مفيش سجل تحصيل فعلي متاح هنا. الإيراد مش بيتحسب من الاشتراكات أو الدفع التجريبي.';
      case ProviderKind.supplements:
        return 'مفيش سجل تحصيل فعلي متاح هنا. الإيراد مش بيتحسب من الطلبات أو الدفع التجريبي.';
    }
  }

  /// The card about the thing this kind writes for its people. Null for a gym
  /// and a supplement company: neither of them writes a plan, and telling one
  /// that it does is the same mistake as giving it a session figure.
  String? get planCardTitle {
    switch (kind) {
      case ProviderKind.gym:
      case ProviderKind.supplements:
        return null;
      case ProviderKind.coach:
        return 'خطة التمرين ملكك';
      case ProviderKind.nutritionist:
        return 'خطة الأسبوع ملكك';
    }
  }

  String? get planCardBody {
    switch (kind) {
      case ProviderKind.gym:
      case ProviderKind.supplements:
        return null;
      case ProviderKind.coach:
        return 'إنت اللي بتكتب الخطة وتعدّلها. العميل بيشوفها للقراءة بس، وأي تعديل منه بيترفض.';
      case ProviderKind.nutritionist:
        return 'إنت اللي بتكتب خطة الأسبوع وتعدّلها. العضو بيشوفها للقراءة بس، وأي تعديل منه بيترفض.';
    }
  }

  /// An account the admin has just made and nobody has joined yet. It gets the
  /// first-run card instead of four empty sections.
  bool get isEmptyAccount =>
      activeClients == 0 && today.isEmpty && members.isEmpty;
}
