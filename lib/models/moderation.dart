/// Reporting, owner suspension and personal blocks, kept apart on purpose.
///
/// A report never blocks anyone. An owner block is app-wide, carries a reason
/// and is reversible. A personal block is reciprocal and only hides two people's
/// messages from each other; everyone else in the group still sees them.
enum ReportStatus { open, reviewed, dismissed }

class MemberReport {
  const MemberReport({
    required this.id,
    required this.reporterId,
    required this.targetId,
    required this.targetName,
    required this.reason,
    required this.at,
    this.groupId = '',
    this.status = ReportStatus.open,
  });
  final String id, reporterId, targetId, targetName, reason, groupId;
  final DateTime at;
  final ReportStatus status;

  MemberReport reviewed(ReportStatus next) => MemberReport(
        id: id,
        reporterId: reporterId,
        targetId: targetId,
        targetName: targetName,
        reason: reason,
        at: at,
        groupId: groupId,
        status: next,
      );
}

class AccountBlock {
  const AccountBlock({
    required this.accountId,
    required this.accountName,
    required this.reason,
    required this.at,
  });
  final String accountId, accountName, reason;
  final DateTime at;
}

class PersonalBlock {
  const PersonalBlock(
      {required this.by, required this.other, required this.at});

  /// Who set the block. Only this person sees it in their own list, and only
  /// their own unblock can remove it.
  final String by;
  final String other;
  final DateTime at;

  /// Reciprocal: either person's block hides both directions, everywhere in
  /// the app, and nobody else's view changes.
  bool hides(String viewer, String author) =>
      (by == viewer && other == author) || (by == author && other == viewer);
}
