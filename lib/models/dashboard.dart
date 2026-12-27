/// Which side of the product a person is looking at. Everyone starts as a
/// member; the rest are review tools or provider accounts enabled by the admin.
enum AppRole { member, gymOwner, coach, nutritionist, admin }

extension AppRoleInfo on AppRole {
  String get label {
    switch (this) {
      case AppRole.member:
        return 'عضو';
      case AppRole.gymOwner:
        return 'صاحب جيم';
      case AppRole.coach:
        return 'مدرب';
      case AppRole.nutritionist:
        return 'أخصائي تغذية';
      case AppRole.admin:
        return 'إدارة';
    }
  }

  bool get hasDashboard => this != AppRole.member;
}

/// One booking on the gym's day sheet.
class DashboardBooking {
  const DashboardBooking({
    required this.memberName,
    required this.planName,
    required this.time,
    required this.code,
    required this.checkedIn,
  });

  final String memberName;
  final String planName;
  final String time;
  final String code;
  final bool checkedIn;
}

/// Something the owner should act on, not just read.
class DashboardAlert {
  const DashboardAlert({
    required this.title,
    required this.detail,
    this.urgent = false,
  });

  final String title;
  final String detail;
  final bool urgent;
}

/// A gym's day and month, as its owner sees it.
class GymDashboard {
  const GymDashboard({
    required this.gymId,
    required this.gymName,
    required this.checkInsToday,
    required this.activeMembers,
    required this.expiringSoon,
    required this.today,
    required this.alerts,
    required this.offersEnabled,
    this.onlineCollectedThisMonth = 0,
    this.grants = const <String>{},
  });

  final String gymId;
  final String gymName;
  final int checkInsToday;
  final int activeMembers;
  final int expiringSoon;
  final List<DashboardBooking> today;
  final List<DashboardAlert> alerts;

  /// Whether the admin has opened this gym's offers slot. A gym with the slot
  /// closed cannot publish an offer, so the screen says so instead of offering
  /// a button that would fail.
  final bool offersEnabled;

  /// What was actually collected online at this gym this month, from the
  /// bookings on record. Zero means nothing was collected, not "unknown".
  final int onlineCollectedThisMonth;

  /// The grant keys the owner has switched on for this provider right now, so
  /// a screen can ask about prices or a duration without a second read.
  final Set<String> grants;

  bool grantOn(String key) => grants.contains(key);

  int get bookingsToday => today.length;
}

class DoorMember {
  const DoorMember(
      {required this.id,
      required this.name,
      required this.lastDigits,
      required this.bookingId,
      required this.status,
      required this.canCheckIn});
  final String id, name, lastDigits, bookingId, status;
  final bool canCheckIn;
}
