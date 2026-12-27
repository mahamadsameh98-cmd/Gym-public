import 'dart:async';

import 'package:flutter/foundation.dart';

import 'sync_engine.dart';

/// Behaves like the real sync without a server: a small queue of changed
/// records, a push on a cadence, a visible state, and failures that recover.
class MockSyncEngine implements SyncEngine {
  MockSyncEngine({
    this.cadence = const Duration(seconds: 20),
    this.latency = const Duration(milliseconds: 600),
    this.failEvery,
  });

  final Duration cadence;
  final Duration latency;

  /// Set to make every Nth push fail, so the failure state can be reviewed.
  final int? failEvery;

  final ValueNotifier<SyncStatus> _status = ValueNotifier<SyncStatus>(
    const SyncStatus(),
  );

  /// collection → ids waiting to go up. Only ids, never payloads, which is what
  /// keeps the push small.
  final Map<String, Set<String>> _queue = <String, Set<String>>{};

  Timer? _timer;
  int _pushes = 0;

  @override
  ValueListenable<SyncStatus> get status => _status;

  @override
  void markChanged(String collection, String id) {
    _queue.putIfAbsent(collection, () => <String>{}).add(id);
    _publish();
  }

  @override
  void start() {
    _timer?.cancel();
    _timer = Timer.periodic(cadence, (_) => syncNow());
    _publish();
  }

  @override
  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  Future<void> syncNow() async {
    final int pending = _pending;
    if (pending == 0) {
      _status.value = SyncStatus(
        state: SyncState.synced,
        lastSyncedAt: _status.value.lastSyncedAt ?? DateTime.now(),
      );
      return;
    }
    _status.value = SyncStatus(state: SyncState.syncing, pending: pending);
    await Future<void>.delayed(latency);
    _pushes++;
    if (failEvery != null && failEvery! > 0 && _pushes % failEvery! == 0) {
      _status.value = SyncStatus(
        state: SyncState.failed,
        pending: pending,
        lastSyncedAt: _status.value.lastSyncedAt,
        message: 'مش قادرين نوصل للسيرفر، هنحاول تاني',
      );
      return;
    }
    _queue.clear();
    _status.value = SyncStatus(
      state: SyncState.synced,
      lastSyncedAt: DateTime.now(),
    );
  }

  int get _pending => _queue.values
      .fold<int>(0, (int sum, Set<String> ids) => sum + ids.length);

  void _publish() {
    if (_status.value.state == SyncState.syncing) {
      return;
    }
    _status.value = SyncStatus(
      state: SyncState.idle,
      pending: _pending,
      lastSyncedAt: _status.value.lastSyncedAt,
    );
  }
}
