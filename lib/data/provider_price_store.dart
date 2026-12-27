import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/provider_price.dart';

/// The price each provider set for itself, kept on the device.
///
/// The same seam as the offers store: this record would be server-side in
/// production, and the member's card and the provider's own screen read it
/// through the client either way, so the two can never show different numbers.
class ProviderPriceStore {
  static const String _key = 'gymreach.provider.prices.v1';

  Future<void> _tail = Future<void>.value();

  Future<T> _serial<T>(Future<T> Function() action) {
    final Future<T> next = _tail.then((_) => action());
    _tail = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  Future<Map<String, dynamic>> _readAll() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      return <String, dynamic>{};
    }
    try {
      final Object? decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } on FormatException {
      return <String, dynamic>{};
    }
  }

  Future<ProviderPrice?> read(String providerId) async {
    final Map<String, dynamic> all = await _readAll();
    final Object? row = all[providerId];
    if (row is! Map<String, dynamic>) {
      return null;
    }
    return ProviderPrice.fromJson(row);
  }

  Future<void> write(String providerId, ProviderPrice price) =>
      _serial(() async {
        final Map<String, dynamic> all = await _readAll();
        all[providerId] = price.toJson();
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString(_key, jsonEncode(all));
      });

  /// Taking the price down leaves the provider with no price on his card
  /// rather than a zero, which a member would read as free.
  Future<void> clear(String providerId) => _serial(() async {
        final Map<String, dynamic> all = await _readAll();
        all.remove(providerId);
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString(_key, jsonEncode(all));
      });
}
