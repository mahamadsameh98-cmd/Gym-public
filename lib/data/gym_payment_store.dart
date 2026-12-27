import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/gym_payment.dart';

/// Where the gym payments live while there is no backend.
///
/// The admin's queue and the gym's own history read the same list, so activating
/// a payment is one write that both sides see.
abstract class GymPaymentStore {
  Future<List<GymPayment>> read();

  Future<void> write(List<GymPayment> payments);
}

class MemoryGymPaymentStore implements GymPaymentStore {
  List<GymPayment> saved = <GymPayment>[];

  @override
  Future<List<GymPayment>> read() async => saved;

  @override
  Future<void> write(List<GymPayment> payments) async => saved = payments;
}

class PrefsGymPaymentStore implements GymPaymentStore {
  static const String _key = 'gymreach.gym.payments.v1';

  @override
  Future<List<GymPayment>> read() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      return <GymPayment>[];
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is List) {
        return <GymPayment>[
          for (final Object? row in decoded)
            if (row is Map<String, dynamic>)
              if (GymPayment.fromJson(row) != null) GymPayment.fromJson(row)!,
        ];
      }
    } on FormatException {
      return <GymPayment>[];
    }
    return <GymPayment>[];
  }

  @override
  Future<void> write(List<GymPayment> payments) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _key, jsonEncode(payments.map((GymPayment p) => p.toJson()).toList()));
  }
}
