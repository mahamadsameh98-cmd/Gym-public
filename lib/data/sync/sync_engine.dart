import 'package:flutter/foundation.dart';

/// What the member sees about their data leaving the device.
enum SyncState { idle, syncing, synced, offline, failed }

class SyncStatus {
  const SyncStatus({
    this.state = SyncState.idle,
    this.pending = 0,
    this.lastSyncedAt,
    this.message,
  });

  final SyncState state;

  /// How many local changes are waiting to go up.
  final int pending;
  final DateTime? lastSyncedAt;

  /// Only set on failure, in the member's words.
  final String? message;

  String get label {
    switch (state) {
      case SyncState.idle:
        if (pending > 0) {
          return 'فيه $pending تغيير مستني';
        }
        // Nothing pushed yet in this session: say so rather than claiming a
        // sync that has not happened.
        return lastSyncedAt == null ? 'لسه ما اتزامنش' : 'متزامن';
      case SyncState.syncing:
        return 'بيتزامن…';
      case SyncState.synced:
        return 'متزامن';
      case SyncState.offline:
        return 'أوفلاين، هيتبعت لما النت يرجع';
      case SyncState.failed:
        return message ?? 'المزامنة وقفت';
    }
  }
}

/// The seam the app syncs through. Local storage is the source of truth; the
/// engine pushes only what changed, on a cadence, and never images or heavy
/// payloads. The real implementation talks to the server contract described in
/// ARCHITECTURE.md; the mock behaves the same way with no network.
abstract class SyncEngine {
  ValueListenable<SyncStatus> get status;

  /// Records that one record changed, so the next push carries it.
  void markChanged(String collection, String id);

  /// Runs a push now, as the pull-to-refresh would.
  Future<void> syncNow();

  void start();
  void stop();
}
