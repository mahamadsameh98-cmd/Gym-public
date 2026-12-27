// The link a scan creates, and the two steps that make it real.
//
// A scan does not identify a person. The provider's dashboard writes a pending
// link holding a hash of the code it saw; the member's own device reads that
// request, and only his confirmation writes his uid onto it. Until then the
// document names nobody, so a code in a screenshot, a forwarded photo or a
// stranger with a scanner learns nothing and can do nothing.
//
// The rules enforce the same three steps; this class only writes what they
// allow.

import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';

class ProviderLinkCollections {
  static const String links = 'providerLinks';

  /// One link per provider per code, so scanning the same member twice asks
  /// him once and reopening the screen does not queue a second request.
  static String idFor({required String providerId, required String codeHash}) =>
      '$providerId-$codeHash';
}

enum ProviderLinkState { pending, confirmed }

/// The hash of a member's code, which is the only thing about the code that is
/// ever stored.
///
/// SHA-256, not a short non-cryptographic hash. The code space is small enough
/// to enumerate, and the pending-request list is where anyone would start, so
/// the hash has to be the kind that does not hand back the code. The code
/// itself is eight characters over a 32-symbol alphabet, which is what makes
/// that space large in the first place.
String providerLinkHashOf(String code) =>
    sha256.convert(utf8.encode(code.trim().toUpperCase())).toString();

class ProviderLink {
  const ProviderLink({
    required this.providerId,
    required this.codeHash,
    required this.state,
    this.providerName = '',
    this.memberId,
    this.memberName,
    this.createdAt,
  });

  final String providerId;

  /// The name the member sees on the request. A member cannot read the
  /// provider's own record, so the name travels on the request the provider
  /// wrote, and it is the only thing he is told about who is asking.
  final String providerName;
  final String codeHash;
  final ProviderLinkState state;

  /// Set by the member's confirmation, and by nothing else.
  final String? memberId;

  /// The name the member chose to give the gym when he accepted. Empty until
  /// then, and never filled from anywhere but his own confirmation.
  final String? memberName;
  final DateTime? createdAt;

  String get id =>
      ProviderLinkCollections.idFor(providerId: providerId, codeHash: codeHash);

  Map<String, dynamic> pendingMap() => <String, dynamic>{
        'providerId': providerId,
        'providerName': providerName,
        'codeHash': codeHash,
        'state': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      };

  /// What the member's device writes. The rules refuse it if it names anyone
  /// but the caller, or if the link is not pending.
  Map<String, dynamic> confirmMap(String uid, {String name = ''}) =>
      <String, dynamic>{
        'memberId': uid,
        // His own name, written by him: the gym has his uid and nothing else,
        // and a member list of uids is not a member list.
        'memberName': name,
        'state': 'confirmed',
      };

  static ProviderLink? fromMap(Map<String, dynamic> m) {
    final Object? providerId = m['providerId'];
    final Object? codeHash = m['codeHash'];
    if (providerId is! String || codeHash is! String) {
      return null;
    }
    return ProviderLink(
      providerId: providerId,
      providerName: m['providerName'] is String ? m['providerName'] as String : '',
      codeHash: codeHash,
      state: m['state'] == 'confirmed'
          ? ProviderLinkState.confirmed
          : ProviderLinkState.pending,
      memberId: m['memberId'] is String ? m['memberId'] as String : null,
      memberName: m['memberName'] is String ? m['memberName'] as String : null,
      createdAt: m['createdAt'] is Timestamp
          ? (m['createdAt'] as Timestamp).toDate()
          : null,
    );
  }
}

/// What the scan screen needs, so a test can drive the flow without a database.
abstract class ProviderLinksApi {
  Future<ProviderLink> requestLink({
    required String providerId,
    required String providerName,
    required String scannedCode,
  });
  /// Writes the hash of the member's own code onto his own account document.
  ///
  /// The rules compare that hash before they let him see a request, so without
  /// it the member's device can never read the scan that is waiting on him.
  /// Only the hash is stored, never the code.
  Future<void> publishCodeHash({required String uid, required String code});

  Future<List<ProviderLink>> pendingForHash(String codeHash);
  Future<void> confirm({
    required ProviderLink link,
    required String uid,
    String name = '',
  });
  Future<ProviderLink?> confirmedLink({
    required String providerId,
    required String codeHash,
  });
}

class ProviderLinksRepository implements ProviderLinksApi {
  ProviderLinksRepository({FirebaseFirestore? db})
      : _db = db ?? FirebaseFirestore.instance;

  /// The repository when Firebase is up, null when it is not. Same reason as
  /// the ledger's: a screen built before Firebase starts must not throw.
  static ProviderLinksApi? tryForApp() {
    try {
      return ProviderLinksRepository();
    } catch (_) {
      return null;
    }
  }

  final FirebaseFirestore _db;

  /// The provider's dashboard, at the scan. Writes the request, not a person.
  Future<ProviderLink> requestLink({
    required String providerId,
    required String providerName,
    required String scannedCode,
  }) async {
    final ProviderLink link = ProviderLink(
      providerId: providerId,
      providerName: providerName,
      codeHash: providerLinkHashOf(scannedCode),
      state: ProviderLinkState.pending,
    );
    await _db
        .collection(ProviderLinkCollections.links)
        .doc(link.id)
        .set(link.pendingMap(), SetOptions(merge: true));
    return link;
  }

  /// The member's device, before it reads: his account document carries the
  /// hash of his code, which is what the rule compares. The write is a merge of
  /// one field, and the members rule already allows `codeHash` on his own
  /// document, so this needs no rule of its own.
  @override
  Future<void> publishCodeHash({
    required String uid,
    required String code,
  }) async {
    await _db.collection('members').doc(uid).set(
      <String, dynamic>{'codeHash': providerLinkHashOf(code)},
      SetOptions(merge: true),
    );
  }

  /// The member's device: the requests waiting on his own code. Read by hash,
  /// which is the only thing his document holds about his code.
  Future<List<ProviderLink>> pendingForHash(String codeHash) async {
    final QuerySnapshot<Map<String, dynamic>> snap = await _db
        .collection(ProviderLinkCollections.links)
        .where('codeHash', isEqualTo: codeHash)
        .where('state', isEqualTo: 'pending')
        .get();
    return <ProviderLink>[
      for (final QueryDocumentSnapshot<Map<String, dynamic>> d in snap.docs)
        if (ProviderLink.fromMap(d.data()) case final ProviderLink l) l,
    ];
  }

  /// The member accepts. His uid is what turns a request into a relationship.
  Future<void> confirm({
    required ProviderLink link,
    required String uid,
    String name = '',
  }) async {
    await _db
        .collection(ProviderLinkCollections.links)
        .doc(link.id)
        .update(link.confirmMap(uid, name: name));
  }

  /// The provider, after the member confirmed: who did I scan, and what do I
  /// have with him. Null until the member has accepted.
  Future<ProviderLink?> confirmedLink({
    required String providerId,
    required String codeHash,
  }) async {
    final DocumentSnapshot<Map<String, dynamic>> doc = await _db
        .collection(ProviderLinkCollections.links)
        .doc(ProviderLinkCollections.idFor(
            providerId: providerId, codeHash: codeHash))
        .get();
    final Map<String, dynamic>? m = doc.data();
    final ProviderLink? link = m == null ? null : ProviderLink.fromMap(m);
    return link?.state == ProviderLinkState.confirmed ? link : null;
  }
}
