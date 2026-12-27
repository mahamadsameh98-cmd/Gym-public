import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/provider_billing.dart';

/// The platform's own record of who has paid, kept on the device.
///
/// It belongs in the platform's documents rather than on the phone that typed
/// it, and it moves there with the rest of the sell path. Until then it is
/// written locally so a code typed once is still there after the app closes.
class ProviderBillingStore {
  static const String _key = 'gymreach.platform.billing.v1';

  Future<Map<String, ProviderBilling>> readAll() async {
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
    final Map<String, ProviderBilling> all = await readAll();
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
  }
}
