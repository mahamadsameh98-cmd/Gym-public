/// Who a broadcast is for. One audience per send: a gym notice never lands in
/// a member's inbox, and there is no combined blast.
enum BroadcastAudience { gyms, members, coaches }

extension BroadcastAudienceLabel on BroadcastAudience {
  String get label {
    switch (this) {
      case BroadcastAudience.gyms:
        return 'الجيمات';
      case BroadcastAudience.members:
        return 'الأعضاء';
      case BroadcastAudience.coaches:
        return 'المدربين';
    }
  }
}

/// One message the platform sent to one audience.
class Broadcast {
  const Broadcast({
    required this.id,
    required this.audience,
    required this.title,
    required this.body,
    required this.sentAt,
    required this.recipients,
  });

  final String id;
  final BroadcastAudience audience;
  final String title;
  final String body;
  final DateTime sentAt;

  /// How many inboxes it reached. Zero is possible and is reported honestly
  /// rather than hidden.
  final int recipients;
}
