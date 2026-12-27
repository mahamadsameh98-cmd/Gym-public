enum PlatformHitKind { member, gym, booking, provider }

class PlatformHit {
  const PlatformHit(this.kind, this.id, this.title, this.subtitle,
      {this.gymId, this.applicationId});
  final PlatformHitKind kind;
  final String id, title, subtitle;
  final String? gymId, applicationId;
}
