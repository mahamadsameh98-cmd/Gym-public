// Providers and their invites, as the database holds them.
//
// One `providers/{providerId}` document per approved provider and one
// `providerInvites/{inviteId}` naming the account that opens it. Both are
// written in the same batch as the approval, because an approval that records
// a decision without opening the door looks finished to both people and is
// worse than a pending application.
//
// The account is the uid the applicant signed up with, so the door opens on
// any device, and the rules refuse it to every other account.

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/admin_dashboard.dart';

class ProviderCollections {
  static const String providers = 'providers';
  static const String invites = 'providerInvites';

  /// The provider an approved application creates. Derived from the
  /// application so a second approval cannot make a second provider.
  static String providerIdFor(String applicationId) => 'p-$applicationId';

  /// The invite is keyed by the account it opens, so the applicant reads one
  /// document he owns by id and the rules never have to trust a query filter.
  static String inviteIdFor(String uid) => uid;
}

/// The two documents an approval writes. Pure data, so the batch that writes
/// them and the tests that read them agree on one shape.
class ApprovalRecords {
  const ApprovalRecords({
    required this.applicationId,
    required this.uid,
    required this.email,
    required this.name,
    required this.phone,
    required this.kind,
    required this.area,
  });

  final String applicationId;
  final String uid;
  final String email;
  final String name;
  final String phone;
  final ProviderKind kind;
  final String area;

  String get providerId => ProviderCollections.providerIdFor(applicationId);

  String get inviteId => ProviderCollections.inviteIdFor(uid);

  Map<String, dynamic> provider() => <String, dynamic>{
        'id': providerId,
        'uid': uid,
        'email': email,
        'name': name,
        'phone': phone,
        'kind': kind.name,
        'area': area,
        'applicationId': applicationId,
        // The platform's switch. Approving opens the door; only the admin can
        // close it again, and closing it is a suspension, not a deletion.
        'active': true,
        'createdAt': FieldValue.serverTimestamp(),
      };

  /// The provider's own page, created with the approval: an approved gym with
  /// no gym document has nowhere to put a name, a photo or a branch, and the
  /// approval would be a door into an empty room.
  Map<String, dynamic> gym() => <String, dynamic>{
        'id': providerId,
        'name': name,
        'kind': kind.name,
        'area': area,
        'specialties': '',
        'ownerUid': uid,
        // A real provider's page, never a seeded one: the flag is how the app
        // tells the catalogue we wrote from a gym that signed up.
        'seed': false,
        'active': true,
        'createdAt': FieldValue.serverTimestamp(),
      };

  /// The first branch, so the gym has a place on the map and something the
  /// platform can activate.
  Map<String, dynamic> branch() => <String, dynamic>{
        'id': 'main',
        'name': 'الفرع الرئيسي',
        'area': area,
        'address': '',
        'active': true,
        'createdAt': FieldValue.serverTimestamp(),
      };

  Map<String, dynamic> invite() => <String, dynamic>{
        'id': inviteId,
        'providerId': providerId,
        'uid': uid,
        'email': email,
        'name': name,
        'phone': phone,
        'kind': kind.name,
        'placement': area,
        'status': InviteStatus.accepted.name,
        'applicationId': applicationId,
        'createdAt': FieldValue.serverTimestamp(),
      };
}

class ProvidersRepository {
  ProvidersRepository({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  /// The invite this account opens, or null. One document per account, read by
  /// its own id: the address is how the invite was written down, the account
  /// is who it is for.
  Future<ProviderInvite?> inviteFor({required String uid}) async {
    if (uid.isEmpty) {
      return null;
    }
    final DocumentSnapshot<Map<String, dynamic>> doc = await _db
        .collection(ProviderCollections.invites)
        .doc(uid)
        .get();
    final Map<String, dynamic>? m = doc.data();
    if (m == null) {
      return null;
    }
    ProviderKind kind = ProviderKind.gym;
    for (final ProviderKind k in ProviderKind.values) {
      if (k.name == m['kind']) {
        kind = k;
      }
    }
    return ProviderInvite(
      id: doc.id,
      name: (m['name'] as String?) ?? '',
      email: (m['email'] as String?) ?? '',
      phone: (m['phone'] as String?) ?? '',
      kind: kind,
      placement: (m['placement'] as String?) ?? '',
      status: InviteStatus.accepted,
      providerId: (m['providerId'] as String?) ?? '',
    );
  }

  /// Whether the provider's dashboard is open. A provider document that is not
  /// there yet still opens: the invite is the door, and only an explicit
  /// switch closes it, the same rule the demo client keeps.
  Future<bool> accessOpen(String providerId) async {
    if (providerId.isEmpty) {
      return false;
    }
    final DocumentSnapshot<Map<String, dynamic>> doc = await _db
        .collection(ProviderCollections.providers)
        .doc(providerId)
        .get();
    if (!doc.exists) {
      return true;
    }
    return (doc.data()?['active'] as bool?) ?? true;
  }
}
