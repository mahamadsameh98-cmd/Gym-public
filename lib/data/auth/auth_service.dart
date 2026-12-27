import 'dart:async';

/// Who is signed in.
///
/// [isOwner] is not a fact about the address: it is read from the owner record
/// on this device (`lib/data/owner/owner_record.dart`), which one account claims
/// once with the build's code. A build made with no code has no owner at all.
class Session {
  const Session({
    required this.memberId,
    required this.email,
    required this.name,
    this.isOwner = false,
    this.isDemoOwner = false,
    this.isSuperAdmin = false,
  });

  final String memberId;
  final String email;
  final String name;

  /// Holds the owner role on this device.
  final bool isOwner;

  /// The demo account that ships with the build, as a label for the review
  /// banner. It grants nothing: this account is an ordinary member.
  final bool isDemoOwner;

  /// The account carries the platform's super-admin role on the server.
  ///
  /// It is a separate fact from [isOwner]: the device record is still claimed
  /// with a code, and this is the role the database holds for the account. An
  /// account with either one may open the platform's screens; neither replaces
  /// the other.
  final bool isSuperAdmin;

  /// Whether this account may open the platform's screens.
  bool get isPlatformAdmin => isOwner || isSuperAdmin;
}

/// The one way an address becomes an identity.
///
/// Trimmed and lower-cased, so " member@example.com " and
/// "member@example.com" are one account. Sign-up, sign-in, the account
/// store and the owner allowlist all go through this, so they cannot drift
/// into disagreeing about which address an account belongs to.
String canonicalEmail(String email) => email.trim().toLowerCase();

/// What starting a password reset produced.
///
/// [reviewCode] is non-null only in the build with no server: the mock has no
/// mailbox to send to, so it hands the code back and the screen shows it. The
/// real service returns null here and the code goes to the member's email.
class PasswordResetTicket {
  const PasswordResetTicket({this.reviewCode, this.accountExists = true});

  final String? reviewCode;

  /// False when this address has no account yet, so the screen can say the
  /// reset is also creating one rather than pretending it found something.
  final bool accountExists;

  bool get sentByEmail => reviewCode == null;
}

/// The demo account that ships with the build.
/// The review account that ships with the build. Its address and password are
/// printed in the app, so it holds no role and no grant an ordinary account does
/// not have.
const String demoOwnerAddress = 'mohamed@gymreach.app';

/// Why a sign-in failed, so a screen can offer the next step instead of only
/// printing the reason. Two failures that read alike to a member are still
/// different facts: "no account here" has a way forward, a wrong password does
/// not.
enum AuthFailureKind {
  noAccountOnDevice,
  wrongCredentials,

  /// The address already has an account: the way forward is to sign in, not to
  /// make a second one.
  emailInUse,
  other,
}

class AuthFailure implements Exception {
  const AuthFailure(this.message, {this.kind = AuthFailureKind.other});

  /// Written for the member, in their own words.
  final String message;

  final AuthFailureKind kind;

  @override
  String toString() => message;
}

/// The seam the app signs in through. The mock behaves like the real thing:
/// it validates, it fails the way a server would, and it keeps the session
/// across restarts. The server implementation replaces this class and nothing
/// in the screens changes.
abstract class AuthService {
  /// Emits the current session, and every change to it, including sign out.
  Stream<Session?> get changes;

  Future<Session?> current();

  /// Who holds the owner role on this device, for the screen that says so.
  Future<Session?> owner();

  Future<Session> signUp({
    required String name,
    String phone = '',
    String referralCode = '',
    required String email,
    required String password,
    required String city,
    required String area,
  });

  /// Applies a referral code to the account that is already signed in. The
  /// code moved out of the sign-up form and into the onboarding, so it arrives
  /// after the account exists; it can still only be used once.
  Future<void> applyReferralCode(String code);

  Future<Session> signIn({required String email, required String password});

  /// Signs in with a Google account.
  ///
  /// The real implementation shows Google's consent screen, gets an ID token
  /// and hands it to the server, which checks it against our client ID before
  /// it creates a session. The app never reads the token itself. Until the
  /// client ID exists (see ARCHITECTURE.md) this resolves to a demo account.
  Future<Session> signInWithGoogle();

  /// Moves the signed-in account to a new address.
  ///
  /// The account starts fresh under the new address: the name and photo stay,
  /// everything earned or bought under the old address does not follow. The old
  /// address stops being a way in. The old data stays on the device under the
  /// old address and is never deleted.
  Future<Session> changeEmail(String newEmail, {String? name});

  /// Starts a password reset for [email].
  Future<PasswordResetTicket> requestPasswordReset(String email);

  /// Finishes it: checks [code] and sets [newPassword]. Creates the account
  /// when the address has none, so a reset can never dead-end on this build.
  Future<void> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  });

  /// Makes the signed-in account the owner of this device, once, with the code
  /// the build was given. Nothing else grants the role: an address on its own
  /// never does.
  Future<Session> claimOwner(String code);

  Future<void> signOut();

  /// Whether the last sign-up made the account but could not finish its record
  /// on the server.
  ///
  /// The account is real and signed in either way, and the record is written on
  /// the next sign-in. The screen says so, because a member who is told nothing
  /// reads a half-made account as a failed one and signs up a second time.
  bool get lastSignUpLeftRecordPending => false;
}
