enum CommunityScope { platform, gym, coach }

enum GroupDecision { none, pending, approved, declined }

class CommunityGroup {
  const CommunityGroup(
      {required this.id,
      required this.name,
      required this.icon,
      required this.scope,
      required this.scopeId,
      required this.ownerId,
      required this.canManage,
      required this.suspended,
      required this.join,
      required this.memberCount});
  final String id, name, icon, scopeId, ownerId;
  final CommunityScope scope;
  final bool canManage, suspended;
  final GroupDecision join;
  final int memberCount;
}

class GroupApplicant {
  const GroupApplicant(this.id, this.name, this.state);
  final String id, name;
  final GroupDecision state;
}

class GroupAuthority {
  const GroupAuthority(
      {required this.memberId,
      required this.name,
      this.owner = false,
      this.premium = false,
      this.providerId = '',
      this.providerScope,
      this.allowedScopeIds = const <String>{}});
  final String memberId, name, providerId;
  final bool owner, premium;
  final CommunityScope? providerScope;
  final Set<String> allowedScopeIds;
}

class GroupNotice implements Exception {
  const GroupNotice(this.message);
  final String message;
}
