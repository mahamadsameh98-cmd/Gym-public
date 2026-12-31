/// How long a screen may wait for the database before it uses what it has.
///
/// Firestore does not fail when a phone has no connection, it waits. A read
/// with no bound is a screen with no bound: the member stands in a gym
/// basement watching a spinner that will never resolve. Every read on a
/// member-facing path is bounded by this, and the code that made the read
/// decides what to show instead, which is always something the device already
/// has.
const Duration kReadBudget = Duration(seconds: 4);

extension BoundedRead<T> on Future<T> {
  /// The same read, refused after [budget] instead of waiting forever.
  Future<T> bounded([Duration budget = kReadBudget]) => timeout(budget);
}
