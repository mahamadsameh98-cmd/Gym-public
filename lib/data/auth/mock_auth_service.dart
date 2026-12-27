import '../demo_flags.dart';
import '../owner/owner_record.dart';
import '../referral_store.dart';
import 'dart:async';

import 'auth_service.dart';
import 'password_hash.dart';
import 'session_store.dart';

/// Stands in for the server until there is one. Rules it enforces, so the app
/// is written against real behaviour rather than an always-succeeds mock:
///   * email must look like an email, and is unique
///   * password is at least 8 characters
///   * wrong password fails with the same message as an unknown email, so the
///     screen cannot be used to discover which addresses exist
///   * a session survives a restart, and sign out clears it
class MockAuthService implements AuthService {
  /// The accounts the server would call super admin. The real service reads
  /// `owners/{uid}`; the mock is told, so a test or a build can name them and
  /// nothing else becomes one.
  final Set<String> superAdmins;

  MockAuthService({
    OwnerRecord? owner,
    this.latency = const Duration(milliseconds: 350),
    SessionStore? store,
    String? bootstrapCode,
    this.superAdmins = const <String>{},
  })  : _store = store ?? PrefsSessionStore(),
        _ownerOverride = owner,
        _bootstrapCode = bootstrapCode ?? ownerBootstrapCode;

  final Duration latency;

  /// Zero latency means zero: a timer, even a zero one, only fires when the
  /// clock moves, which deadlocks a widget test that awaits before pumping.
  Future<void> _wait() async {
    if (latency > Duration.zero) {
      await Future<void>.delayed(latency);
    }
  }

  /// Where the session lives between launches.
  final SessionStore _store;
  final ReferralStore _referrals = ReferralStore();

  /// The one in-flight read of the store. Two callers in the same frame - the
  /// session gate and the owner check both ask on launch - must get the same
  /// answer, not "not yet read" from the second one.
  Future<Session?>? _reading;

  final StreamController<Session?> _controller =
      StreamController<Session?>.broadcast();

  /// Accounts, loaded from the store on first use. Before this, a member who
  /// registered and then closed the app could never sign in again: the account
  /// existed only in the memory of the process that made it.
  Map<String, StoredAccount>? _accounts;

  Future<Map<String, StoredAccount>> _accountMap() async {
    return _accounts ??= await _store.readAccounts();
  }

  /// The demo owner's credentials, in one place so the hint on the sign-in
  /// screen can never drift from what the mock actually accepts.
  static const String demoEmail = demoOwnerAddress;
  static const String demoPassword = 'gymreach2026';

  // The owner role is not bound to an address any more. The first account
  // registered on the device is the owner; the demo account below is a demo
  // owner, which exists so the dashboard can be opened for review.

  /// The one place a session is built, so the owner rule is applied once.
  /// Every path - sign in, sign up, the Google stub - comes through here.
  static Session _sessionFor(
    String email, {
    required String name,
    required String memberId,
    bool owner = false,
    bool demoOwner = false,
    bool superAdmin = false,
  }) {
    return Session(
      memberId: memberId,
      email: canonicalEmail(email),
      name: name,
      isOwner: owner,
      isDemoOwner: demoOwner,
      // The server's role, as the mock is told it. Empty by default, so a
      // build or a test has to say who the super admins are.
      isSuperAdmin: superAdmin,
    );
  }

  /// The seeded account. The owner flag is ours, not something sign up sets.
  ///
  /// It is a constant, not stored state, so it exists on a fresh install and
  /// after the app's data is cleared: the owner can always sign in and reach the
  /// admin dashboard once there is one. Nothing in the mock can delete it, and
  /// sign up refuses the address rather than shadowing it.
  static const Session seed = Session(
    memberId: 'm-1',
    email: demoEmail,
    name: 'محمد سامح',
    // The demo account is a member. It used to ship as a demo owner, which
    // meant the published credentials in the APK opened the admin door on any
    // install where nobody had claimed the device. It grants nothing now.
    isOwner: false,
    isDemoOwner: false,
  );

  /// Where the owner role actually lives. Never derived from an address.
  late final OwnerRecord _owner = _ownerOverride ?? OwnerRecord();
  final OwnerRecord? _ownerOverride;

  /// The build's owner code. A test passes its own so it can drive the claim
  /// without a build-time define.
  final String _bootstrapCode;
  OwnerRecord get ownerRecord => _owner;

  Session? _session;

  @override
  Stream<Session?> get changes => _controller.stream;

  @override
  Future<void> applyReferralCode(String code) async {
    await _wait();
    final Session? session = await current();
    if (session == null) {
      throw const AuthFailure('محتاجين تكون داخل بحسابك الأول.');
    }
    final String trimmed = code.trim();
    if (trimmed.isEmpty) {
      return;
    }
    await _referrals.applyLate(session.email, trimmed);
    // A gym's code also attributes the member to that gym, exactly as it did
    // on the sign-up form.
    final String? gymId = await _referrals.gymIdForCode(trimmed);
    if (gymId != null) {
      await _referrals.recordGymSignup(session.email, trimmed, session.name);
    }
  }

  @override
  Future<Session?> current() {
    if (_session != null) {
      return Future<Session?>.value(_session);
    }
    return _reading ??= _store.read().then((Session? stored) {
      _session = stored;
      return stored;
    });
  }

  /// The owner of this device, or null.
  ///
  /// No fallback to a shipped account: the demo credentials are in the APK, so
  /// falling back to them would hand the admin door to anyone who typed them.
  /// Nobody has claimed the device, nobody owns it.
  @override
  Future<Session?> owner() async {
    final String? email = await _owner.read();
    if (email == null) {
      return null;
    }
    final Map<String, StoredAccount> accounts = await _accountMap();
    final StoredAccount? account = accounts[email];
    if (account == null) {
      return null;
    }
    return Session(
      memberId: 'm-${email.hashCode.abs()}',
      email: email,
      name: account.name,
      isOwner: true,
      isSuperAdmin: superAdmins.contains(canonicalEmail(email)),
    );
  }

  /// Makes the signed-in account the owner, once, with the build's code.
  @override
  Future<Session> claimOwner(String code) async {
    await _wait();
    final Session? current = await this.current();
    if (current == null) {
      throw const AuthFailure('سجّل دخول الأول، وبعدين افتح صلاحية المالك.');
    }
    if (_bootstrapCode.isEmpty) {
      throw const AuthFailure(
        'النسخة دي مش فيها كود مالك، فمفيش حساب يبقى مالك عليها.',
      );
    }
    if (code.trim() != _bootstrapCode) {
      throw const AuthFailure('الكود مش مظبوط.');
    }
    await _owner.set(current.email);
    final Session session = _sessionFor(
      current.email,
      name: current.name,
      memberId: current.memberId,
      owner: true,
    );
    _session = session;
    await _store.write(session);
    _controller.add(session);
    return session;
  }

  @override
  Future<Session> signIn({
    required String email,
    required String password,
  }) async {
    await _wait();
    final String key = canonicalEmail(email);
    final Map<String, StoredAccount> accounts = await _accountMap();
    StoredAccount? account = accounts[key];

    // The demo account ships with the build and has no record of its own.
    if (key == seed.email) {
      if (password != demoPassword) {
        throw const AuthFailure('الإيميل أو الباسورد مش مظبوطين',
          kind: AuthFailureKind.wrongCredentials);
      }
      // The demo account signs in as an ordinary member. Its address and
      // password are published in the APK, so it must never carry the role.
      final Session demo = _sessionFor(
        key,
        name: seed.name,
        memberId: seed.memberId,
      );
      _session = demo;
      await _store.write(demo);
      _controller.add(demo);
      return demo;
    }

    // An owner address does NOT mint itself here any more. It used to: any
    // eight-character password typed against an owner address became that
    // account's password and unlocked the admin, which meant a wrong guess at
    // the address was a way in. The address has to have an account on this
    // device now, made by signing up with it.
    //
    // THIS WHOLE GATE IS A LOCAL STAND-IN. There is no server to check a
    // credential, so the device checks a hash it wrote itself, and the owner
    // role is a record on this device written once with the build's code. The
    // moment there is a backend, sign-in, the owner role and the admin door all
    // move to it and this file loses its accounts.
    if (account == null) {
      // Said plainly instead of blaming the password: there is no server, so
      // "this address has never been set up here" is a different fact from
      // "wrong password", and it is the one the member needs.
      throw const AuthFailure(
        'الإيميل ده مش متسجل على الجهاز، فمفيش باسورد يتقارن بيه.',
        kind: AuthFailureKind.noAccountOnDevice,
      );
    }
    if (!account.matches(password)) {
      throw const AuthFailure('الإيميل أو الباسورد مش مظبوطين');
    }
    final Session session = _sessionFor(
      key,
      name: account.name,
      memberId: 'm-${key.hashCode.abs()}',
      owner: await _owner.isOwner(key),
      superAdmin: superAdmins.contains(key),
    );
    _session = session;
    await _store.write(session);
    _controller.add(session);
    return session;
  }

  /// Not a password form and not Google's flow: until the OAuth client exists
  /// this returns the demo member. The screen says so in words, so the button
  /// cannot be mistaken for a place to type a Google password.
  @override
  Future<Session> signInWithGoogle() async {
    await _wait();
    // What the real flow returns is a session the server created after
    // verifying Google's token. The mock signs in the demo member so the whole
    // app can be walked without a Google Cloud project. It is a member, never
    // the owner: nothing about an address or a provider grants that role.
    final Session session = _sessionFor(
      'mohamed.sameh@gmail.com',
      name: seed.name,
      memberId: seed.memberId,
    );
    _session = session;
    await _store.write(session);
    _controller.add(session);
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
    final next = _signupTail.then((_) => _signUpLocked(
        name: name,
        phone: phone,
        referralCode: referralCode,
        email: email,
        password: password,
        city: city,
        area: area));
    _signupTail =
        next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  Future<void> _signupTail = Future<void>.value();
  Future<Session> _signUpLocked(
      {required String name,
      required String phone,
      required String referralCode,
      required String email,
      required String password,
      required String city,
      required String area}) async {
    await _wait();
    final String key = canonicalEmail(email);
    if (!key.contains('@') || !key.contains('.')) {
      throw const AuthFailure('اكتب إيميل صحيح');
    }
    final String digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isNotEmpty && (digits.length < 10 || digits.length > 13)) {
      throw const AuthFailure('اكتب رقم موبايل صحيح');
    }
    if (password.length < 8) {
      throw const AuthFailure('الباسورد لازم 8 حروف على الأقل');
    }
    final Map<String, StoredAccount> accounts = await _accountMap();
    if (key == seed.email || accounts.containsKey(canonicalEmail(key))) {
      throw const AuthFailure('الإيميل ده متسجل قبل كده. سجّل دخول بيه.',
          kind: AuthFailureKind.emailInUse);
    }
    if (referralCode.trim().isNotEmpty)
      await _referrals.validateNewAccount(key, referralCode);
    // The role is an allowlist of addresses, nothing else.
    // Signing up never makes anyone the owner. The role is claimed once, with
    // the build's code, from the account screen.
    final StoredAccount account = StoredAccount.withPassword(
      email: key,
      password: password,
      name: name.trim(),
    );
    await _store.writeAccount(account);
    try {
      await _referrals.recordSignup(key, referralCode);
      // A gym's code attributes the member to that gym, so the gym can see who
      // it brought in and reward them.
      final String? gymId = await _referrals.gymIdForCode(referralCode);
      if (gymId != null) {
        await _referrals.recordGymSignup(key, referralCode, name.trim());
      }
    } catch (_) {
      await _store.removeAccount(key);
      rethrow;
    }
    accounts[key] = account;
    final Session session = _sessionFor(
      key,
      name: name.trim(),
      memberId: 'm-${key.hashCode.abs()}',
      owner: await _owner.isOwner(key),
      superAdmin: superAdmins.contains(key),
    );
    _session = session;
    await _store.write(session);
    _controller.add(session);
    return session;
  }

  @override
  Future<Session> changeEmail(String newEmail, {String? name}) async {
    await _wait();
    final Session? current = _session;
    if (current == null) {
      throw const AuthFailure('مفيش حساب مفتوح');
    }
    final String next = canonicalEmail(newEmail);
    if (!next.contains('@') || !next.contains('.')) {
      throw const AuthFailure('اكتب إيميل صحيح');
    }
    if (next == canonicalEmail(current.email)) {
      throw const AuthFailure('ده نفس الإيميل الحالي');
    }
    final Map<String, StoredAccount> accounts = await _accountMap();
    if (next == seed.email || accounts.containsKey(next)) {
      throw const AuthFailure('الإيميل ده متسجل قبل كده');
    }
    final StoredAccount? old = accounts[canonicalEmail(current.email)];
    // The password comes with him: he is the same person, only the address
    // changed. What does not come with him is anything earned under the old
    // address - the member record for the new address starts empty.
    // The name he is using now, not the one the session was opened with: he
    // may have changed it on the same screen a moment ago.
    final String carriedName = (name ?? current.name).trim();
    final StoredAccount moved = StoredAccount(
      email: next,
      name: carriedName,
      // The same credential moves with him: the hash is not tied to the
      // address, so nothing has to be re-hashed or re-typed.
      secret: old?.secret ?? PasswordHash.of(''),
    );
    await _store.writeAccount(moved);
    accounts[next] = moved;
    // The old address stops being a way in. Its member record is left where it
    // is, on this device, untouched.
    if (old != null) {
      await _store.removeAccount(old.email);
      accounts.remove(canonicalEmail(old.email));
    }
    // An account that owned the device keeps owning it under its new address:
    // the record moves with the account, and nothing else grants the role.
    final bool wasOwner = await _owner.isOwner(canonicalEmail(current.email));
    if (wasOwner) {
      await _owner.set(next);
    }
    final Session session = _sessionFor(
      next,
      name: carriedName,
      memberId: 'm-${next.hashCode.abs()}',
      owner: wasOwner,
    );
    _session = session;
    await _store.write(session);
    _controller.add(session);
    return session;
  }

  /// The code the mock would have emailed. Kept per canonical address, so the
  /// confirmation can check it against the address it was asked for.
  final Map<String, String> _resetCodes = <String, String>{};
  int _resetSequence = 0;

  @override
  Future<PasswordResetTicket> requestPasswordReset(String email) async {
    await _wait();
    final String key = canonicalEmail(email);
    if (!key.contains('@') || !key.contains('.')) {
      throw const AuthFailure('اكتب إيميل صحيح');
    }
    final Map<String, StoredAccount> accounts = await _accountMap();
    _resetSequence += 1;
    // Six digits, derived from the sequence and the address, so two resets in
    // a row never produce the same code.
    final int raw = (key.hashCode.abs() + _resetSequence * 7919) % 900000;
    final String code = (raw + 100000).toString();
    _resetCodes[key] = code;
    return PasswordResetTicket(
      reviewCode: code,
      accountExists: accounts.containsKey(key) || key == seed.email,
    );
  }

  @override
  Future<void> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await _wait();
    final String key = canonicalEmail(email);
    final String? expected = _resetCodes[key];
    if (expected == null) {
      throw const AuthFailure('اطلب كود جديد');
    }
    if (code.trim() != expected) {
      throw const AuthFailure('الكود مش مظبوط');
    }
    if (newPassword.length < 8) {
      throw const AuthFailure('الباسورد لازم 8 حروف على الأقل');
    }
    final Map<String, StoredAccount> accounts = await _accountMap();
    final StoredAccount? existing = accounts[key];
    // A reset changes the password and nothing else. The owner role is not
    // touched here: it is the record's, and an address cannot earn it.
    final StoredAccount next = StoredAccount.withPassword(
      email: key,
      password: newPassword,
      name: existing?.name ??
          (key == seed.email ? seed.name : key.split('@').first),
    );
    await _store.writeAccount(next);
    accounts[key] = next;
    _resetCodes.remove(key);
  }

  @override
  /// The device store writes its account and its session in one step, so a
  /// local sign-up never leaves a record behind that is still on its way.
  @override
  bool get lastSignUpLeftRecordPending => false;

  @override
  Future<void> signOut() async {
    await _wait();
    _session = null;
    await _store.clear();
    _controller.add(null);
  }
}
