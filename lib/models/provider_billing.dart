/// What a provider pays the platform, and the code that ties the payment to
/// the account.
///
/// The money moves outside the app: the provider sends an InstaPay transfer and
/// then sends the platform owner the reference. That reference is the code, and
/// the owner typing it in is what links the payment to the account. Nothing
/// here charges anyone, and nothing here is a gateway.
class ProviderBilling {
  const ProviderBilling({
    required this.providerId,
    this.code = '',
    this.activeUntil,
    this.branchId,
  });

  final String providerId;

  /// The reference the provider sent after paying. Empty until it arrives: an
  /// account with no code has not paid, and the screen says so.
  final String code;

  /// The last day the account is paid for. Null when it never was.
  final DateTime? activeUntil;

  /// Set only when the platform activates per branch rather than per provider.
  /// The provider-level record stays the default, so switching the rule is a
  /// setting rather than a rewrite.
  final String? branchId;

  bool get active => activeUntil != null && activeUntil!.isAfter(DateTime.now());

  /// Days left, or how many days ago it lapsed. Negative is lapsed.
  int get daysLeft =>
      activeUntil == null ? 0 : activeUntil!.difference(DateTime.now()).inDays;

  ProviderBilling copyWith({
    String? code,
    DateTime? activeUntil,
    String? branchId,
  }) =>
      ProviderBilling(
        providerId: providerId,
        code: code ?? this.code,
        activeUntil: activeUntil ?? this.activeUntil,
        branchId: branchId ?? this.branchId,
      );
}
