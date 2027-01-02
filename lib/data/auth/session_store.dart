import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../owner/owner_record.dart';
import 'auth_service.dart';
import 'password_hash.dart';

/// An account the device knows about, so signing in works after a restart.
///
/// THIS IS A LOCAL STAND-IN FOR A SERVER, NOT A DESIGN. A real backend keeps
/// the account and checks the password there; the device would never hold one.
/// Until that exists the device checks the password itself, against a salted,
/// stretched hash: the password is never written down, and the file is only
/// worth something to someone who can also guess the password.
class StoredAccount {
  const StoredAccount({
    required this.email,
    required this.name,
    required this.secret,
  });

  final String email;
  final String name;

  /// The salt and the hash, never the password.
  final PasswordHash secret;

  // There is no owner field here on purpose. The role lives in the owner
  // record, written once by the bootstrap, so a row on the device cannot carry
  // it and a stored row cannot hand it out.

  /// A new account, hashing [password] once and keeping only the result.
  factory StoredAccount.withPassword({
    required String email,
    required String password,
    required String name,
  }) =>
      StoredAccount(
        email: email,
        name: name,
        secret: PasswordHash.of(password),
      );

  bool matches(String password) => secret.matches(password);

  /// Replaces the password, keeping the account itself.
  StoredAccount withNewPassword(String password) => StoredAccount(
        email: email,
        name: name,
        secret: PasswordHash.of(password),
      );

  Map<String, String> toJson() => <String, String>{
        'email': email,
        'name': name,
        'salt': secret.salt,
        'hash': secret.hash,
      };

  static StoredAccount? fromJson(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final Object? email = raw['email'];
    if (email is! String || email.isEmpty) {
      return null;
    }
    final Object? name = raw['name'];
    final String display =
        name is String && name.isNotEmpty ? name : email.split('@').first;
    final Object? salt = raw['salt'];
    final Object? hash = raw['hash'];
    if (salt is String && hash is String && salt.isNotEmpty) {
      return StoredAccount(
        email: email,
        name: display,
        secret: PasswordHash(salt: salt, hash: hash),
      );
    }
    // A row written before the password was hashed: it carries the password in
    // clear. It is hashed on the way in, so the next write removes it, and the
    // account keeps working in between.
    final Object? legacy = raw['password'];
    if (legacy is String) {
      return StoredAccount.withPassword(
        email: email,
        password: legacy,
        name: display,
      );
    }
    return null;
  }
}

/// Where the signed-in session is kept between launches.
///
/// The member who signed in yesterday is still the member who opens the app
/// today: a session that only lives in memory sends him back to the sign-in
/// screen every time the phone kills the app. Nothing secret is stored in the
/// session, only who is signed in.
abstract class SessionStore {
  Future<Session?> read();

  Future<void> write(Session session);

  Future<void> clear();

  /// The accounts this device knows, by lower-cased address.
  Future<Map<String, StoredAccount>> readAccounts();

  Future<void> writeAccount(StoredAccount account);

  /// Forgets one address. Used when the member moves their account to a new
  /// address: the old address must stop being a way in, while the data it
  /// earned stays on the device untouched.
  Future<void> removeAccount(String email) async {}
}

/// The session and the accounts on the device, as small JSON strings.
class PrefsSessionStore implements SessionStore {
  PrefsSessionStore({OwnerRecord? owner}) : _owner = owner ?? OwnerRecord();

  static const String _key = 'gymreach.session.v1';
  static const String _accountsKey = 'gymreach.accounts.v1';

  /// The one place that knows who owns this device. A launch reads the role
  /// from here and from nowhere else: the session file says who is signed in,
  /// never what they are allowed to do.
  final OwnerRecord _owner;

  /// Where the session and the accounts live.
  ///
  /// A file of the app's own, not shared_preferences. On Android that is one
  /// XML file holding every setting the app has, and Android backs a prefs file
  /// up whole: with the accounts inside it, the salted password hash would have
  /// gone to the phone's Google backup alongside the workout log. This file is
  /// excluded from both backup paths, so a restore on a fresh install brings
  /// the member's data back without bringing a way in.
  ///
  /// With no plugin (a test, or a platform without a files directory) it falls
  /// back to the prefs, which is exactly where it used to be.
  Future<_Store> get _store async {
    final File? file = await _sessionFile();
    if (file == null) {
      return _PrefsStore(await SharedPreferences.getInstance());
    }
    final _FileStore store = _FileStore(file);
    if (!file.existsSync()) {
      // The one-time move. Whatever the prefs still hold is copied into the
      // file and then taken out of the prefs, so the backup stops carrying it
      // from the first launch of this build, and nothing is lost on the way.
      await _moveOutOfPrefs(store);
    }
    return store;
  }

  Future<void> _moveOutOfPrefs(_FileStore store) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    for (final String key in <String>[_key, _accountsKey]) {
      final String? value = prefs.getString(key);
      if (value != null && value.isNotEmpty) {
        await store.setString(key, value);
        await prefs.remove(key);
      }
    }
  }

  static Future<File?> _sessionFile() async {
    // Under `flutter test` there is no platform channel to answer this, and
    // asking hangs the binding rather than failing it. The tests keep the
    // prefs they already set up, which is also the fallback for a platform
    // with no files directory.
    if (Platform.environment['FLUTTER_TEST'] == 'true') {
      return null;
    }
    try {
      final Directory dir = await getApplicationSupportDirectory()
          .timeout(const Duration(seconds: 3));
      return File('${dir.path}/session.v1.json');
    } on Object {
      return null;
    }
  }

  @override
  Future<Session?> read() async {
    final _Store prefs = await _store;
    final String? raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      final Object? email = decoded['email'];
      final Object? memberId = decoded['memberId'];
      if (email is! String || email.isEmpty || memberId is! String) {
        return null;
      }
      final Object? name = decoded['name'];
      // Asked of the owner record on every launch. The session file names an
      // account; it cannot name an owner, and neither can the address in it.
      final bool owner = await _owner.isOwner(email);
      return Session(
        memberId: memberId,
        email: email,
        name: name is String && name.isNotEmpty ? name : email.split('@').first,
        isOwner: owner,
        isDemoOwner:
            canonicalEmail(email) == demoOwnerAddress || decoded['demo'] == '1',
      );
    } on FormatException {
      // A store written by an older build, or a half-written one. Sign in
      // again rather than crash on launch.
      return null;
    }
  }

  @override
  Future<void> write(Session session) async {
    final _Store prefs = await _store;
    await prefs.setString(
      _key,
      jsonEncode(<String, String>{
        'memberId': session.memberId,
        'email': session.email,
        'name': session.name,
        'demo': session.isDemoOwner ? '1' : '0',
      }),
    );
  }

  @override
  Future<void> clear() async {
    final _Store prefs = await _store;
    await prefs.remove(_key);
  }

  @override
  Future<Map<String, StoredAccount>> readAccounts() async {
    final _Store prefs = await _store;
    final String? raw = prefs.getString(_accountsKey);
    if (raw == null || raw.isEmpty) {
      return <String, StoredAccount>{};
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) {
        return <String, StoredAccount>{};
      }
      final Map<String, StoredAccount> out = <String, StoredAccount>{};
      for (final Object? item in decoded) {
        final StoredAccount? account = StoredAccount.fromJson(item);
        if (account != null) {
          out[canonicalEmail(account.email)] = account;
        }
      }
      // A store written before the password was hashed carries it in clear.
      // Reading has already turned those rows into hashes, so the file is
      // rewritten once here and the plaintext stops existing on this device.
      if (raw.contains('"password"')) {
        await prefs.setString(
          _accountsKey,
          jsonEncode(
              out.values.map((StoredAccount a) => a.toJson()).toList()),
        );
      }
      return out;
    } on FormatException {
      return <String, StoredAccount>{};
    }
  }

  @override
  Future<void> removeAccount(String email) async {
    final Map<String, StoredAccount> accounts = await readAccounts();
    accounts.remove(canonicalEmail(email));
    final _Store prefs = await _store;
    await prefs.setString(
      _accountsKey,
      jsonEncode(accounts.values.map((StoredAccount a) => a.toJson()).toList()),
    );
  }

  @override
  Future<void> writeAccount(StoredAccount account) async {
    final Map<String, StoredAccount> accounts = await readAccounts();
    accounts[canonicalEmail(account.email)] = account;
    final _Store prefs = await _store;
    await prefs.setString(
      _accountsKey,
      jsonEncode(accounts.values.map((StoredAccount a) => a.toJson()).toList()),
    );
  }
}


/// The three things the session store asks of its storage, so the same code
/// runs over a file of the app's own or, when there is no files directory, over
/// the shared preferences it used to use.
abstract class _Store {
  String? getString(String key);

  Future<void> setString(String key, String value);

  Future<void> remove(String key);
}

class _PrefsStore implements _Store {
  _PrefsStore(this._prefs);

  final SharedPreferences _prefs;

  @override
  String? getString(String key) => _prefs.getString(key);

  @override
  Future<void> setString(String key, String value) =>
      _prefs.setString(key, value);

  @override
  Future<void> remove(String key) => _prefs.remove(key);
}

/// One small JSON object per file, read and written whole. A file this size is
/// not worth a database, and a whole-file write is what makes a half-written
/// account list impossible: the temp file is renamed into place.
class _FileStore implements _Store {
  _FileStore(this._file);

  final File _file;
  Map<String, String>? _cache;

  Map<String, String> _load() {
    final Map<String, String>? cached = _cache;
    if (cached != null) {
      return cached;
    }
    Map<String, String> data = <String, String>{};
    if (_file.existsSync()) {
      try {
        final Object? decoded = jsonDecode(_file.readAsStringSync());
        if (decoded is Map<String, dynamic>) {
          data = <String, String>{
            for (final MapEntry<String, dynamic> e in decoded.entries)
              if (e.value is String) e.key: e.value as String,
          };
        }
      } on Object {
        // A file that cannot be read is an empty store: sign in again rather
        // than crash on launch.
        data = <String, String>{};
      }
    }
    _cache = data;
    return data;
  }

  void _flush() {
    final Map<String, String> data = _load();
    final Directory dir = _file.parent;
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    final File temp = File('${_file.path}.tmp');
    temp.writeAsStringSync(jsonEncode(data), flush: true);
    temp.renameSync(_file.path);
  }

  @override
  String? getString(String key) => _load()[key];

  @override
  Future<void> setString(String key, String value) async {
    _load()[key] = value;
    _flush();
  }

  @override
  Future<void> remove(String key) async {
    _load().remove(key);
    _flush();
  }
}
