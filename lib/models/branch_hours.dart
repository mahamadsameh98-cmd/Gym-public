/// A branch's opening hours, split the way the gym runs them: a men's window
/// and, when the gym has one, a separate women's window.
///
/// Hours are stored as minutes from midnight so a comparison or a sort is
/// arithmetic, and only the label turns them into what a member reads.
class BranchHours {
  const BranchHours({
    required this.branchId,
    required this.menOpen,
    required this.menClose,
    this.womenOpen,
    this.womenClose,
  });

  final String branchId;
  final int menOpen;
  final int menClose;

  /// Null when the branch runs no women's window at all.
  final int? womenOpen;
  final int? womenClose;

  bool get hasWomen => womenOpen != null && womenClose != null;

  String get menLabel => '${hourLabel(menOpen)} - ${hourLabel(menClose)}';

  String get womenLabel =>
      hasWomen ? '${hourLabel(womenOpen!)} - ${hourLabel(womenClose!)}' : '';

  BranchHours copyWith({
    int? menOpen,
    int? menClose,
    int? womenOpen,
    int? womenClose,
    bool clearWomen = false,
  }) =>
      BranchHours(
        branchId: branchId,
        menOpen: menOpen ?? this.menOpen,
        menClose: menClose ?? this.menClose,
        womenOpen: clearWomen ? null : (womenOpen ?? this.womenOpen),
        womenClose: clearWomen ? null : (womenClose ?? this.womenClose),
      );

  /// 360 -> "6 ص", 780 -> "1 م".
  static String hourLabel(int minutes) {
    final int h24 = (minutes ~/ 60) % 24;
    final int minute = minutes % 60;
    final int h12 = h24 % 12 == 0 ? 12 : h24 % 12;
    final String suffix = h24 < 12 ? 'ص' : 'م';
    if (minute == 0) {
      return '$h12 $suffix';
    }
    return '$h12:${minute.toString().padLeft(2, '0')} $suffix';
  }
}
