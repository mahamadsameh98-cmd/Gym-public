import 'dart:async';

import 'auth_service.dart';

/// Sign-in that cannot dead-end a member whose account exists on the server.
///
/// The device's own record is a convenience: it makes a returning member's
/// sign-in instant and works with no network. It must never be the authority,
/// and tonight it was: an update wiped the app's data, the local record went
/// with it, and a member with an account on the server was told his address was
/// not registered here and left on a login screen.
///
/// So the local check runs first and, when it says "this device has never seen
/// this address", the same credentials are offered to the server before the
/// member is refused. A wrong password is still a wrong password: only that one
/// answer falls through.
class ResilientAuthService implements AuthService {
  ResilientAuthService({
    required this.local,
    required this.server,
  });

  final AuthService local;

  /// The server-backed service, or null when it cannot be started (no network,
  /// no Firebase project on the build). Null means the local answer stands.
  final Future<AuthService?> Function() server;

  final StreamController<Session?> _out = StreamController<Session?>.broadcast();
  StreamSubscription<Session?>? _sub;

  Stream<Session?> get changes {
    _sub ??= local.changes.listen(
      _out.add,
      onError: _out.addError,
    );
    return _out.stream;
  }

  @override
  @override
  Future<void> applyReferralCode(String code) => local.applyReferralCode(code);

  Future<Session?> current() => local.current();

  @override
  Future<Session> signIn({
    required String email,
    required String password,
  }) async {
    try {
      return await local.signIn(email: email, password: password);
    } on AuthFailure catch (failure) {
      if (failure.kind != AuthFailureKind.noAccountOnDevice) {
        rethrow;
      }
      final AuthService? remote = await _server();
      if (remote == null) {
        rethrow;
      }
      final Session session;
      try {
        session = await remote.signIn(email: email, password: password);
      } on AuthFailure {
        // The server's own answer about the credential: pass it on as it is.
        rethrow;
      } on Object {
        // No project, no network, no platform: the server could not answer, so
        // the member gets the answer this build would have given him anyway.
        rethrow;
      }
      // The member is in: tell whoever is listening, the same way a local
      // sign-in would.
      if (!_out.isClosed) {
        _out.add(session);
      }
      return session;
    }
  }

  /// Starts the server path, and never lets it hold the screen: a build with no
  /// project, no network or no platform answers null within a few seconds and
  /// the local answer stands.
  Future<AuthService?> _server() async {
    try {
      return await server().timeout(const Duration(seconds: 6));
    } on Object {
      return null;
    }
  }

  // Everything else is the local service's, unchanged: signing up, changing an
  // address, resetting a password and the owner claim all still happen on the
  // device until the server owns them.

  @override
  Future<Session?> owner() => local.owner();

  @override
  Future<Session> signUp({
    required String name,
    String phone = '',
    String referralCode = '',
    required String email,
    required String password,
    required String city,
    required String area,
  }) =>
      local.signUp(
        name: name,
        phone: phone,
        referralCode: referralCode,
        email: email,
        password: password,
        city: city,
        area: area,
      );

  @override
  Future<Session> signInWithGoogle() => local.signInWithGoogle();

  @override
  Future<Session> changeEmail(String newEmail, {String? name}) =>
      local.changeEmail(newEmail, name: name);

  @override
  Future<PasswordResetTicket> requestPasswordReset(String email) =>
      local.requestPasswordReset(email);

  @override
  Future<void> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) =>
      local.confirmPasswordReset(
        email: email,
        code: code,
        newPassword: newPassword,
      );

  @override
  Future<Session> claimOwner(String code) => local.claimOwner(code);

  @override
  Future<void> signOut() => local.signOut();

  @override
  bool get lastSignUpLeftRecordPending => local.lastSignUpLeftRecordPending;
}
