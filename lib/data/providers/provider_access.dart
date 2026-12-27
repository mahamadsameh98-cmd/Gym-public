// Which app an account opens: the member's, or the provider's own dashboard.
//
// The door is an invite naming the account. With Firebase up the invite is a
// document the admin's approval writes, so the door opens on any device the
// applicant signs in on; without Firebase (a widget test, the preview harness)
// the invite lives in the demo client, exactly as before.

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../models/admin_dashboard.dart';
import '../api_client.dart';
import 'providers_repository.dart';

abstract class ProviderAccess {
  /// The invite this address opens, or null for an ordinary member.
  Future<ProviderInvite?> inviteFor(String email);

  /// Whether the platform has this provider's dashboard open right now.
  Future<bool> accessOpen(String providerId);

  static ProviderAccess forApp(ApiClient api) => Firebase.apps.isEmpty
      ? ApiProviderAccess(api)
      : FirestoreProviderAccess();
}

/// The demo record: the client's own invites.
class ApiProviderAccess implements ProviderAccess {
  ApiProviderAccess(this._api);

  final ApiClient _api;

  @override
  Future<ProviderInvite?> inviteFor(String email) => _api.providerFor(email);

  @override
  Future<bool> accessOpen(String providerId) =>
      _api.providerAccessOpen(providerId);
}

/// The database: the invite the approval wrote, found by the account it names.
///
/// The address is how the invite was written down, but the account is the uid,
/// so a provider who signs in with the address he applied with finds his own
/// door and nobody else's. The rules refuse every other read.
class FirestoreProviderAccess implements ProviderAccess {
  FirestoreProviderAccess({ProvidersRepository? repository, FirebaseAuth? auth})
      : _repo = repository ?? ProvidersRepository(),
        _auth = auth ?? FirebaseAuth.instance;

  final ProvidersRepository _repo;
  final FirebaseAuth _auth;

  @override
  Future<ProviderInvite?> inviteFor(String email) async {
    final User? user = _auth.currentUser;
    if (user == null) {
      return null;
    }
    return _repo.inviteFor(uid: user.uid);
  }

  @override
  Future<bool> accessOpen(String providerId) => _repo.accessOpen(providerId);
}
