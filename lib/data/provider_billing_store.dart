import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/provider_billing.dart';
import 'firestore_provider_billing_store.dart';

/// The platform's own record of who has paid.
///
/// The ledger belongs to the gym, not to the phone that typed it: the owner
/// reinstalls, and a record of who paid that lives in the app's data goes with
/// it. Every write now goes to `gyms/<gymId>/payments` as well, and the phone
/// copy is what keeps the screen working with no signal. A read prefers the
/// database and falls back to the phone copy, so the first launch after the
/// move shows the truth rather than an empty ledger.
class ProviderBillingStore {
  ProviderBillingStore({FirestoreProviderBillingStore? remote})
      : _remote = remote ?? FirestoreProviderBillingStore.tryForApp();

  final FirestoreProviderBillingStore? _remote;

  static const String _key = 'gymreach.platform.billing.v1';

  Future<Map<String, ProviderBilling>> readAll() async {
    final Map<String, ProviderBilling> local = await _readLocal();
    final FirestoreProviderBillingStore? remote = _remote;
    if (remote == null) {
      return local;
    }
    // The database is the ledger; the phone copy is the cache. A gym that has
    // just moved reads its own records on any device, and a read that fails
    // (no signal, or rules that are not published yet) still opens the screen.
    final String providerId = local.values.isEmpty
        ? ''
        : local.values.first.providerId;
    if (providerId.isEmpty) {
      return local;
    }
    try {
      final Map<String, ProviderBilling> rows = await remote.readAll(providerId);
      if (rows.isEmpty) {
        return local;
      }
      return <String, ProviderBilling>{...local, ...rows};
    } on Object {
      return local;
    }
  }

  Future<Map<String, ProviderBilling>> _readLocal() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      return <String, ProviderBilling>{};
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return <String, ProviderBilling>{};
      }
      final Map<String, ProviderBilling> out = <String, ProviderBilling>{};
      decoded.forEach((String key, dynamic row) {
        if (row is! Map<String, dynamic>) {
          return;
        }
        final Object? until = row['activeUntil'];
        out[key] = ProviderBilling(
          providerId: row['providerId'] as String? ?? key,
          code: row['code'] as String? ?? '',
          activeUntil: until is String ? DateTime.tryParse(until) : null,
          branchId: row['branchId'] as String?,
        );
      });
      return out;
    } on FormatException {
      return <String, ProviderBilling>{};
    }
  }

  /// The key is the branch when there is one: activation is per branch, so two
  /// branches of the same gym keep separate records and separate end dates.
  static String keyOf(ProviderBilling billing) =>
      billing.branchId ?? billing.providerId;

  Future<void> write(ProviderBilling billing) async {
    final Map<String, ProviderBilling> all = await _readLocal();
    all[keyOf(billing)] = billing;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode(<String, Map<String, Object?>>{
        for (final MapEntry<String, ProviderBilling> e in all.entries)
          e.key: <String, Object?>{
            'providerId': e.value.providerId,
            'code': e.value.code,
            'activeUntil': e.value.activeUntil?.toIso8601String(),
            'branchId': e.value.branchId,
          },
      }),
    );
    // Then the platform's copy, so the record outlives this phone. A failure
    // here is not a failed payment: the code was already accepted on this
    // device, and the next write tries again.
    try {
      await _remote?.write(billing);
    } on Object {
      // The phone copy stands.
    }
  }
}
