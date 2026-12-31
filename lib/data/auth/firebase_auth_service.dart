import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:shared_preferences/shared_preferences.dart';

import '../demo_flags.dart';
import '../firebase/member_document.dart';
import '../owner/owner_record.dart';
import 'auth_service.dart';

/// Accounts on the real Firebase project.
///
/// Sign-up, sign-in and one member document, and nothing else: every other
/// screen still reads the app's own local data, so this is the first step of
/// the staged move and not a rewrite. The session it returns is the same
/// [Session] the rest of the app already understands.
///
/// The errors are the same [AuthFailure] kinds the local service throws, so a
/// screen cannot tell which one it is talking to and the dead-end fix works
/// with either.
class FirebaseAuthService implements AuthService {
  FirebaseAuthService({
    fb.FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    Duration readBudget = const Duration(seconds: 3),
  })  : _auth = auth ?? fb.FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance,
        _readBudget = readBudget;

  final fb.FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final OwnerRecord _owner = OwnerRecord();

  /// How long a database read may hold a session up.
  ///
  /// The session itself is the device's: these two reads only add the name the
  /// account was created with and the role the server gave it. Firestore does
  /// not fail on a phone with no network, it waits, and the account screen sat
  /// blank while it did. Three seconds is longer than a read takes on a working
  /// connection and short enough that nobody watches it.
  final Duration _readBudget;

  /// The last answer each read gave, kept on the device, so a session that
  /// comes up with no network still carries the name and role it had last time.
  static String _nameKey(String uid) => 'auth.name.v1:$uid';
  static String _adminKey(String uid) => 'auth.superadmin.v1:$uid';

  Future<SharedPreferences?> _prefs() async {
    try {
      return await SharedPreferences.getInstance();
    } on Object {
      return null;
    }
  }

  /// The owner record for the signed-in address, kept here so the session
  /// stream can answer without a device read on every event.
  String? _ownerEmail;

  /// Set when a sign-up made the account and the record did not land.
  bool _recordPending = false;

  @override
  bool get lastSignUpLeftRecordPending => _recordPending;

  @override
  Stream<Session?> get changes =>
      _auth.authStateChanges().asyncMap((fb.User? user) async {
        if (user == null) {
          return null;
        }
        // A device read that fails must not cancel the stream: an error here
        // used to leave the app on the sign-in screen with a session that
        // existed. The role is the only thing the record decides, so losing it
        // costs the owner his door, never the member his session.
        try {
          _ownerEmail = await _owner.read();
        } on Object {
          _ownerEmail = null;
        }
        // The name comes from the account, and from its record when the
        // account has none: a session that arrives with no name makes the app
        // greet the member by his address.
        //
        // The server role is asked for here too. The stream is what the app
        // listens to for the whole session, so a session that arrives through
        // it without the role is a session that loses the role the moment the
        // account state changes — which is exactly what happened to the first
        // account given an owners document.
        return _sessionWithRole(user);
      });

  @override
  @override
  Future<void> applyReferralCode(String code) async {
    // The server has to own this: a code applied from the client could be
    // replayed. Until the endpoint exists, say so instead of pretending.
    throw const AuthFailure(
        'كود الدعوة محتاج السيرفر، وده لسه مش متاح في النسخة دي.');
  }

  Future<Session?> current() async {
    final fb.User? user = _auth.currentUser;
    if (user == null) {
      return null;
    }
    try {
      _ownerEmail = await _owner.read();
    } on Object {
      _ownerEmail = null;
    }
    return _sessionWithRole(user);
  }

  /// The name the account gave at sign-up.
  ///
  /// `displayName` is set on the account, but it can be missing on an account
  /// created before that write landed, and then the app showed the part of the
  /// address before the @. The member document is the account's own record and
  /// carries the name it was created with, so it is read when the account's
  /// display name is empty. Best effort: a read that fails costs the name, not
  /// the session.
  Future<String?> _nameFor(fb.User user) async {
    final String display = user.displayName?.trim() ?? '';
    if (display.isNotEmpty) {
      return display;
    }
    final SharedPreferences? prefs = await _prefs();
    final String? remembered = prefs?.getString(_nameKey(user.uid));
    try {
      final DocumentSnapshot<Map<String, dynamic>> snap = await _firestore
          .collection('members')
          .doc(user.uid)
          .get()
          .timeout(_readBudget);
      final Object? name = snap.data()?['name'];
      if (name is String && name.trim().isNotEmpty) {
        await prefs?.setString(_nameKey(user.uid), name.trim());
        return name.trim();
      }
    } on Object {
      // No document, no network, no permission: the session still stands, and
      // the name it learned on an earlier run is the one it shows.
    }
    return remembered;
  }

  /// The owner role is the device's owner record (plus a verified address on
  /// this path), not an address in a list. It is not a server-set claim yet:
  /// see docs/owner-server-side.md for what that would take.
  @override
  Future<Session?> owner() async {
    final Session? session = await current();
    if (session == null || !session.isOwner) {
      return null;
    }
    return session;
  }

  @override
  Future<Session> signUp({
    required String name,
    String phone = '',
    String referralCode = '',
    required String email,
    required String password,
    required String city,
    required String area,
  }) async {
    _recordPending = false;
    try {
      final fb.UserCredential credential =
          await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final fb.User? user = credential.user;
      if (user == null) {
        throw const AuthFailure('الحساب ما اتخلقش. جرّب تاني.');
      }
      await user.updateDisplayName(name);
      final MemberDocument document = MemberDocument(
        uid: user.uid,
        email: user.email ?? email.trim(),
        name: name,
        city: city,
        area: area,
        createdAt: DateTime.now(),
      );
      // The member document is the account's own record. A failure here does
      // not undo the account: the account exists and is signed in, and the next
      // sign-in writes the document if it is missing. It must not fail the
      // sign-up either, which is what it used to do: the member was created on
      // the server and then told nothing had happened.
      if (!await _tryWriteMemberDocument(document)) {
        // Said out loud on the way in, not swallowed: the account is real, its
        // record is still on its way, and the member is told which one it is.
        _recordPending = true;
      }
      return _sessionFor(user, name: name);
    } on fb.FirebaseAuthException catch (e) {
      // An address that already has an account is not a dead end. The account
      // may be the one this very form made a moment ago and did not finish, or
      // one the member made and never got into; either way the password in the
      // form is the password that opens it, so it is tried before he is sent
      // off to sign in by hand.
      if (_isEmailInUse(e)) {
        final Session? recovered = await _signInQuietly(email, password);
        if (recovered != null) {
          return recovered;
        }
      }
      throw _failureFor(e);
    }
  }

  @override
  Future<Session> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final fb.UserCredential credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final fb.User? user = credential.user;
      if (user == null) {
        throw const AuthFailure('الدخول ما تمش. جرّب تاني.');
      }
      // A document read that fails (offline, rules, project) must not read as
      // "sign-in refused": the credential was accepted, so the member is in.
      try {
        await _ensureMemberDocument(user);
      } on Object {
        // The account is signed in; the document is written on a later launch.
      }
      try {
        _ownerEmail = await _owner.read();
      } on Object {
        _ownerEmail = null;
      }
      return _sessionWithRole(user);
    } on fb.FirebaseAuthException catch (e) {
      throw _failureFor(e);
    }
  }

  @override
  Future<Session> signInWithGoogle() async {
    // No OAuth client was registered for the Android app, so this flow cannot
    // work yet. It says so instead of pretending to sign in.
    throw const AuthFailure(
      'الدخول بحساب جوجل لسه مش متظبط على المشروع، فمش هيفتح حاجة.',
      kind: AuthFailureKind.other,
    );
  }

  @override
  Future<Session> changeEmail(String newEmail, {String? name}) async {
    final fb.User? user = _auth.currentUser;
    if (user == null) {
      throw const AuthFailure('مفيش حساب مفتوح.');
    }
    try {
      // Firebase sends a confirmation link before the address changes, which
      // is the right order: an address that was typed wrong must not become
      // the account's login.
      await user.verifyBeforeUpdateEmail(newEmail.trim());
      if (name != null && name.trim().isNotEmpty) {
        await user.updateDisplayName(name.trim());
      }
      await _firestore.collection('members').doc(user.uid).set(
        <String, dynamic>{
          'email': newEmail.trim(),
          if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
        },
        SetOptions(merge: true),
      );
      return _sessionFor(user, name: name?.trim());
    } on fb.FirebaseAuthException catch (e) {
      throw _failureFor(e);
    }
  }

  /// Firebase sends its own reset mail. There is no review code to hand back,
  /// and the screen already handles a ticket that was sent by email.
  @override
  Future<PasswordResetTicket> requestPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
      return const PasswordResetTicket();
    } on fb.FirebaseAuthException catch (e) {
      throw _failureFor(e);
    }
  }

  @override
  Future<void> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    try {
      await _auth.confirmPasswordReset(code: code, newPassword: newPassword);
    } on fb.FirebaseAuthException catch (e) {
      throw _failureFor(e);
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  // ---------------------------------------------------------------------

  bool _isEmailInUse(fb.FirebaseAuthException e) {
    final String code = e.code
        .trim()
        .toLowerCase()
        .replaceFirst(RegExp(r'^error_'), '')
        .replaceAll('_', '-');
    return code == 'email-already-in-use';
  }

  /// The account behind an "already in use" answer, opened with the credentials
  /// the form already holds. Null when they do not open it, and then the screen
  /// says what it says: the address has an account and the way in is to sign in.
  Future<Session?> _signInQuietly(String email, String password) async {
    try {
      return await signIn(email: email, password: password);
    } on Object {
      return null;
    }
  }

  /// Writes the account's record, with one retry.
  ///
  /// A single failed write used to leave the account without its record until
  /// something happened to open the app again. The second try costs a moment
  /// and covers the ordinary case: a phone that was between networks.
  Future<bool> _tryWriteMemberDocument(MemberDocument document) async {
    for (int attempt = 0; attempt < 2; attempt++) {
      try {
        await _writeMemberDocument(document);
        return true;
      } on Object {
        // Tried once more below.
      }
    }
    return false;
  }

  Future<void> _ensureMemberDocument(fb.User user) async {
    final DocumentReference<Map<String, dynamic>> ref =
        _firestore.collection('members').doc(user.uid);
    final DocumentSnapshot<Map<String, dynamic>> snap = await ref.get();
    if (snap.exists) {
      return;
    }
    await _tryWriteMemberDocument(MemberDocument(
      uid: user.uid,
      email: user.email ?? '',
      name: user.displayName ?? '',
      city: '',
      area: '',
      createdAt: DateTime.now(),
    ));
  }

  Future<void> _writeMemberDocument(MemberDocument document) =>
      _firestore
          .collection('members')
          .doc(document.uid)
          .set(document.toMap(), SetOptions(merge: true));

  /// Owner on the server path needs two things, and a typed address is neither:
  /// the address is verified on the account, and this device holds the owner
  /// record written once with the build's code. A server-set custom claim
  /// replaces the record when the project gets one; until then this is the
  /// honest stopgap, and it is device-scoped rather than address-derived.
  Future<bool> _isOwner(fb.User user) async {
    if (!user.emailVerified) {
      return false;
    }
    final String? record = await _owner.read();
    return record != null && record == canonicalEmail(user.email ?? '');
  }

  @override
  Future<Session> claimOwner(String code) async {
    final fb.User? user = _auth.currentUser;
    if (user == null) {
      throw const AuthFailure('سجّل دخول الأول، وبعدين افتح صلاحية المالك.');
    }
    if (!user.emailVerified) {
      await user.sendEmailVerification();
      throw const AuthFailure(
        'لازم تأكّد الإيميل الأول. بعتلك رابط تأكيد على بريدك، افتحه وبعدين جرّب تاني.',
      );
    }
    if (ownerBootstrapCode.isEmpty) {
      throw const AuthFailure(
        'النسخة دي مش فيها كود مالك، فمفيش حساب يبقى مالك عليها.',
      );
    }
    if (code.trim() != ownerBootstrapCode) {
      throw const AuthFailure('الكود مش مظبوط.');
    }
    await _owner.set(user.email ?? '');
    _ownerEmail = canonicalEmail(user.email ?? '');
    return _sessionFor(user);
  }

  Session? _sessionOf(fb.User? user) {
    if (user == null) {
      return null;
    }
    return _sessionFor(user);
  }

  /// The platform's own record for an account: `owners/{uid}`, written by hand
  /// in the console or by a script with the Admin SDK, and refused to every
  /// client write by the rules. Reading it is the only thing the app does with
  /// it, and a failed read is not an error: it means "not a super admin".
  Future<bool> _isSuperAdmin(fb.User user) async {
    final SharedPreferences? prefs = await _prefs();
    try {
      final DocumentSnapshot<Map<String, dynamic>> snap = await _firestore
          .collection('owners')
          .doc(user.uid)
          .get()
          .timeout(_readBudget);
      final Map<String, dynamic>? data = snap.exists ? snap.data() : null;
      final Object? role = data?['role'];
      final bool admin =
          role is String && role.trim().toLowerCase() == 'superadmin';
      await prefs?.setBool(_adminKey(user.uid), admin);
      return admin;
    } on Object {
      // No network: the role the server last gave this account stands, and an
      // account that was never an admin is never made one by a failed read.
      return prefs?.getBool(_adminKey(user.uid)) ?? false;
    }
  }

  Session _sessionFor(fb.User user,
          {String? name, bool isSuperAdmin = false}) =>
      Session(
        memberId: user.uid,
        email: user.email ?? '',
        name: name ?? user.displayName ?? '',
        // Never the address on its own: the record, and a verified address.
        isOwner: user.emailVerified &&
            _ownerEmail != null &&
            _ownerEmail == canonicalEmail(user.email ?? ''),
        // Filled by [_sessionWithRole], which asks the database.
        isSuperAdmin: isSuperAdmin,
      );

  /// The session, with the name the account was created with and the role the
  /// server gave it.
  ///
  /// Both reads run together and both are bounded by [_readBudget], so a phone
  /// with no network costs at most one budget instead of two, and the session
  /// comes back either way.
  Future<Session> _sessionWithRole(fb.User user) async {
    final List<Object?> both = await Future.wait<Object?>(<Future<Object?>>[
      _nameFor(user),
      _isSuperAdmin(user),
    ]);
    return _sessionFor(
      user,
      name: both[0] as String?,
      isSuperAdmin: both[1] as bool,
    );
  }

  AuthFailure _failureFor(fb.FirebaseAuthException e) =>
      authFailureFor(e.code, e.message);
}

/// The same facts the local service reports, in the same words: an address with
/// no account is a way forward, a wrong password is not. Kept away from the
/// service so the mapping can be read and tested without Firebase running.
AuthFailure authFailureFor(String rawCode, String? message) {
  // The plugin hands back the native code as it comes. Firebase's own codes are
  // written in one place as 'email-already-in-use' and in another as
  // 'ERROR_EMAIL_ALREADY_IN_USE', so both spellings are read as the same fact
  // instead of one of them falling through to a vague failure.
  final String code = rawCode
      .trim()
      .toLowerCase()
      .replaceFirst(RegExp(r'^error_'), '')
      .replaceAll('_', '-');
  switch (code) {
    case 'user-not-found':
      // A server answered this, so the device has nothing to do with it: the
      // account does not exist at all.
      return const AuthFailure(
          'مفيش حساب بالإيميل ده. سجّل حساب جديد.',
          kind: AuthFailureKind.noAccountOnDevice,
        );
    case 'wrong-password':
    case 'invalid-credential':
    case 'invalid-login-credentials':
      return const AuthFailure('الإيميل أو الباسورد مش مظبوطين',
            kind: AuthFailureKind.wrongCredentials);
    case 'email-already-in-use':
      return const AuthFailure(
          'الإيميل ده عليه حساب بالفعل. سجّل الدخول بيه بدل ما تعمل واحد جديد.',
          kind: AuthFailureKind.emailInUse,
        );
    case 'weak-password':
      return const AuthFailure('الباسورد قصير. خليه 6 حروف أو أرقام على الأقل.');
    case 'invalid-email':
      return const AuthFailure('الإيميل مش مكتوب صح.');
    case 'network-request-failed':
      return const AuthFailure(
            'مفيش نت. جرّب تاني لما الشبكة ترجع.');
    case 'operation-not-allowed':
      // The project has Email/Password switched off. Nothing the member can do
      // on the phone fixes it, so the message does not ask him to try again.
      return const AuthFailure(
        'الدخول بالإيميل مش مفعّل على المشروع نفسه، فمحدش يقدر يسجّل دلوقتي.',
      );
    case 'too-many-requests':
      return const AuthFailure(
            'محاولات كتير في وقت قصير. استنى شوية وجرّب تاني.');
    default:
      return AuthFailure(message ?? 'حصلت مشكلة. جرّب تاني.');
  }
}
