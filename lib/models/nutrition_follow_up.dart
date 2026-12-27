/// The nutrition side's data, shaped around its one rule: nothing exists for a
/// member until they subscribe to a provider, and nothing after that is
/// written by the member except the intake they were asked to fill.
library;

/// Who is asking. The mock refuses a write from the wrong side the way a
/// server would, so a screen cannot get away with something the rule forbids.
enum Actor { member, provider }

/// Raised when a caller tries something their side is not allowed to do.
class PermissionDenied implements Exception {
  const PermissionDenied(this.message);

  final String message;

  @override
  String toString() => 'PermissionDenied: $message';
}

/// A member's paid relationship with one nutritionist. This is the permission
/// boundary for the whole nutrition side.
class NutritionSubscription {
  const NutritionSubscription({
    required this.providerId,
    required this.providerName,
    required this.plan,
    required this.startedOn,
    required this.active,
  });

  final String providerId;
  final String providerName;

  /// "شهري" or "3 شهور".
  final String plan;

  /// "من 12 نوفمبر".
  final String startedOn;
  final bool active;
}

/// The one-time intake. The member fills it after the provider opens it, and
/// the four facts at the top come from the profile: they are asked once, in
/// onboarding, and never again here.
class IntakeForm {
  const IntakeForm({
    required this.memberId,
    required this.memberName,
    required this.sex,
    required this.heightCm,
    required this.weightKg,
    required this.ageYears,
    required this.opened,
    required this.submitted,
    this.goal = '',
    this.activity = '',
    this.mealsPerDay = 3,
    this.conditions = const <String>[],
    this.otherCondition = '',
    this.notes = '',
  });

  final String memberId;
  final String memberName;

  /// Read-only from the profile.
  final String sex;
  final int heightCm;
  final int weightKg;
  final int ageYears;

  /// False until the provider opens it for this member.
  final bool opened;
  final bool submitted;

  final String goal;
  final String activity;
  final int mealsPerDay;

  /// The conditions ticked from the list.
  final List<String> conditions;

  /// The "أخرى" free-text box, for anything the list does not cover.
  final String otherCondition;
  final String notes;

  IntakeForm copyWith({
    String? goal,
    String? activity,
    int? mealsPerDay,
    List<String>? conditions,
    String? otherCondition,
    String? notes,
    bool? submitted,
    bool? opened,
  }) {
    return IntakeForm(
      memberId: memberId,
      memberName: memberName,
      sex: sex,
      heightCm: heightCm,
      weightKg: weightKg,
      ageYears: ageYears,
      opened: opened ?? this.opened,
      submitted: submitted ?? this.submitted,
      goal: goal ?? this.goal,
      activity: activity ?? this.activity,
      mealsPerDay: mealsPerDay ?? this.mealsPerDay,
      conditions: conditions ?? this.conditions,
      otherCondition: otherCondition ?? this.otherCondition,
      notes: notes ?? this.notes,
    );
  }
}

/// The conditions shown first: the ones a nutritionist here asks about every
/// day. Anything else from the paper sits behind "حاجات تانية" so nothing is
/// lost and the screen stays readable.
const List<String> intakeConditionsPrimary = <String>[
  'سكر',
  'ضغط',
  'كوليسترول',
  'الغدة الدرقية',
  'القولون العصبي',
  'حساسية من أكل',
  'مشاكل في الكبد',
  'مشاكل في الكلى',
];

/// The rest of the list, behind the expander. PCOS is only offered to women:
/// it changes the plan, and it is meaningless on a male form.
const List<String> intakeConditionsMore = <String>[
  'أنيميا',
  'حصوات المرارة',
  'أملاح الكلى',
  'قرحة المعدة',
  'صداع نصفي ودوخة',
  'حساسية الصدر',
  'مشاكل القلب',
  'خشونة المفاصل',
  'تساقط الشعر',
];

const String pcosCondition = 'تكيس مبايض';

/// Everything the form can offer, in the order it appears.
List<String> intakeConditionsFor({required bool female}) {
  return <String>[
    ...intakeConditionsPrimary,
    if (female) pcosCondition,
    ...intakeConditionsMore,
  ];
}

/// The activity levels, in the words the plan is built from.
const List<String> intakeActivityLevels = <String>[
  'قاعد معظم اليوم',
  'حركة خفيفة',
  'بتمرن 3 أيام',
  'بتمرن 5 أيام',
  'شغل بدني',
];
