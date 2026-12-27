import 'package:flutter/widgets.dart';

import 'sync_engine.dart';

/// Makes the one sync engine reachable from any screen, so a write can record
/// itself and a header can show the state.
class SyncScope extends InheritedWidget {
  const SyncScope({super.key, required this.engine, required super.child});

  final SyncEngine engine;

  static SyncEngine of(BuildContext context) {
    final SyncScope? scope =
        context.dependOnInheritedWidgetOfExactType<SyncScope>();
    assert(scope != null, 'No SyncScope above this widget');
    return scope!.engine;
  }

  /// For screens that only want to report a change, without rebuilding when the
  /// status moves.
  static SyncEngine? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SyncScope>()?.engine;

  @override
  bool updateShouldNotify(SyncScope oldWidget) => engine != oldWidget.engine;
}
