/// Review-only policy. Neither this model nor a QR string grants admission.
/// Production must supply trusted eligibility, timestamps and atomic scanning.
enum RewardPassKind { singleClass, weekly }

class RewardPass {
  const RewardPass(
      {required this.id,
      required this.gymId,
      required this.kind,
      this.expiresAt,
      this.used = 0});
  final String id, gymId;
  final RewardPassKind kind;

  /// Provided by the issuer; the start policy for a weekly pass is not set.
  final DateTime? expiresAt;
  final int used;
  int get admissionLimit => kind == RewardPassKind.weekly ? 7 : 1;
  int get admissionsLeft => (admissionLimit - used).clamp(0, admissionLimit);
  bool activeAt(DateTime now) =>
      admissionsLeft > 0 &&
      (expiresAt == null
          ? kind == RewardPassKind.singleClass
          : now.isBefore(expiresAt!));
  RewardPass? afterAdmission(
      {required String gym, required DateTime serverTime}) {
    if (gym != gymId || !activeAt(serverTime)) return null;
    return RewardPass(
        id: id, gymId: gymId, kind: kind, expiresAt: expiresAt, used: used + 1);
  }
}

/// Gym-owned offers, separate from platform-controlled pass policies.
enum GymRewardStart { redemption, firstAdmission }

class GymRewardTerms {
  const GymRewardTerms(
      {required this.pointCost, this.days, this.admissions, this.start});
  final int pointCost;
  final int? days, admissions;
  final GymRewardStart? start;
  bool get valid =>
      pointCost > 0 &&
      (days != null || admissions != null) &&
      (days == null ? start == null : days! > 0 && start != null) &&
      (admissions == null || admissions! > 0);
}

/// Gym-owned reward terms evaluated with explicit timestamps. Review logic
/// only: no issuance, and a first-admission start with no activation deadline
/// stays open by policy, not by default here.
class GymRewardPass {
  const GymRewardPass(
      {required this.terms,
      required this.redeemedAt,
      this.firstAdmissionAt,
      this.used = 0});
  final GymRewardTerms terms;
  final DateTime redeemedAt;
  final DateTime? firstAdmissionAt;
  final int used;

  DateTime? get expiresAt {
    final int? days = terms.days;
    if (days == null) return null;
    final DateTime? start = terms.start == GymRewardStart.redemption
        ? redeemedAt
        : firstAdmissionAt;
    return start?.add(Duration(days: days));
  }

  int? get admissionsLeft {
    final int? limit = terms.admissions;
    return limit == null ? null : (limit - used).clamp(0, limit);
  }

  bool activeAt(DateTime now) {
    if (!terms.valid) return false;
    final DateTime? end = expiresAt;
    if (end != null && !now.isBefore(end)) return false;
    final int? left = admissionsLeft;
    return left == null || left > 0;
  }

  /// Returns the pass after one successful scan, or null when it is spent.
  GymRewardPass? afterAdmission(DateTime now) {
    if (!activeAt(now)) return null;
    return GymRewardPass(
        terms: terms,
        redeemedAt: redeemedAt,
        firstAdmissionAt: firstAdmissionAt ?? now,
        used: used + 1);
  }
}
