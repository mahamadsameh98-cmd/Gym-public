import 'package:flutter/widgets.dart';

/// Says whether the shell around it is being read by someone without an
/// account.
///
/// A guest sees the same lists a member sees, on the same data, with the same
/// «تجريبي» labels. What a guest does not have is an identity, so the screens
/// that would write something for him ask him to register first. That check
/// needs to be synchronous - a button has to decide before it opens a sheet -
/// and the session is read asynchronously, so the flag rides down the tree
/// instead.
class GuestScope extends InheritedWidget {
  const GuestScope({super.key, required this.guest, required super.child});

  final bool guest;

  /// False above the app and inside a signed-in session: a screen with no
  /// [GuestScope] above it is not a guest screen, so the gate stays open and
  /// nothing changes for a member.
  static bool of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<GuestScope>()?.guest ??
        false;
  }

  @override
  bool updateShouldNotify(GuestScope oldWidget) => guest != oldWidget.guest;
}
