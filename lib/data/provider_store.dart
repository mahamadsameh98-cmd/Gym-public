import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/admin_dashboard.dart';

/// The provider journey, kept on the device.
///
/// Applications a member sends from inside the app, the address each one came
/// from, and the invites that approval created. It lives here because this
/// build has no server: the same records would be server-side in production,
/// and this file is the seam where that swap happens. Ordered writes, so two
/// events in the same moment cannot lose one another.
class ProviderStore {
  Future<void> _tail = Future<void>.value();

  Future<T> _serial<T>(Future<T> Function() action) {
    final Future<T> next = _tail.then((_) => action());
    _tail = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  static const String _applicationsKey = 'gymreach.provider.applications.v1';
  static const String _emailsKey = 'gymreach.provider.applicationEmails.v1';
  static const String _invitesKey = 'gymreach.provider.invites.v1';
  static const String _grantsKey = 'gymreach.provider.grants.v1';
  static const String _branchesKey = 'gymreach.provider.branches.v1';

  Map<String, dynamic> _applicationJson(ProviderApplication a) =>
      <String, dynamic>{
        'id': a.id,
        'name': a.name,
        'kind': a.kind.name,
        'area': a.area,
        'phone': a.phone,
        'submitted': a.submitted,
        'certificates': a.certificates,
        'lat': a.lat,
        'lng': a.lng,
      };

  ProviderApplication _application(Map<String, dynamic> row) =>
      ProviderApplication(
        id: row['id'] as String,
        name: row['name'] as String,
        kind: ProviderKind.values.firstWhere(
          (ProviderKind k) => k.name == row['kind'],
          orElse: () => ProviderKind.gym,
        ),
        area: row['area'] as String,
        phone: row['phone'] is String ? row['phone'] as String : '',
        submitted: row['submitted'] as String,
        certificates: (row['certificates'] as List<dynamic>)
            .map((dynamic c) => c as String)
            .toList(),
        lat: (row['lat'] as num?)?.toDouble(),
        lng: (row['lng'] as num?)?.toDouble(),
      );

  Map<String, dynamic> _inviteJson(ProviderInvite i) => <String, dynamic>{
        'id': i.id,
        'name': i.name,
        'email': i.email,
        'phone': i.phone,
        'kind': i.kind.name,
        'placement': i.placement,
        'status': i.status.name,
        'providerId': i.providerId,
      };

  ProviderInvite _invite(Map<String, dynamic> row) => ProviderInvite(
        id: row['id'] as String,
        name: row['name'] as String,
        email: row['email'] as String,
        phone: row['phone'] is String ? row['phone'] as String : '',
        kind: ProviderKind.values.firstWhere(
          (ProviderKind k) => k.name == row['kind'],
          orElse: () => ProviderKind.gym,
        ),
        placement: row['placement'] as String,
        status: InviteStatus.values.firstWhere(
          (InviteStatus s) => s.name == row['status'],
          orElse: () => InviteStatus.pending,
        ),
        providerId: row['providerId'] as String,
      );

  Future<List<ProviderApplication>> applications() => _serial(() async {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        final String? raw = prefs.getString(_applicationsKey);
        if (raw == null) return <ProviderApplication>[];
        return (jsonDecode(raw) as List<dynamic>)
            .map((dynamic row) =>
                _application(row as Map<String, dynamic>))
            .toList();
      });

  Future<Map<String, String>> applicationEmails() => _serial(() async {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        final String? raw = prefs.getString(_emailsKey);
        if (raw == null) return <String, String>{};
        return (jsonDecode(raw) as Map<String, dynamic>)
            .map((String key, dynamic value) =>
                MapEntry<String, String>(key, value as String));
      });

  Future<List<ProviderInvite>> invites() => _serial(() async {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        final String? raw = prefs.getString(_invitesKey);
        if (raw == null) return <ProviderInvite>[];
        return (jsonDecode(raw) as List<dynamic>)
            .map((dynamic row) => _invite(row as Map<String, dynamic>))
            .toList();
      });

  Future<void> addApplication(
          ProviderApplication application, String email) =>
      _serial(() async {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        final String? raw = prefs.getString(_applicationsKey);
        final List<dynamic> rows =
            raw == null ? <dynamic>[] : jsonDecode(raw) as List<dynamic>;
        if (!rows.any((dynamic row) =>
            (row as Map<String, dynamic>)['id'] == application.id)) {
          rows.add(_applicationJson(application));
          await prefs.setString(_applicationsKey, jsonEncode(rows));
        }
        final String? emailsRaw = prefs.getString(_emailsKey);
        final Map<String, dynamic> emails = emailsRaw == null
            ? <String, dynamic>{}
            : jsonDecode(emailsRaw) as Map<String, dynamic>;
        emails[application.id] = email;
        await prefs.setString(_emailsKey, jsonEncode(emails));
      });

  Future<void> removeApplication(String id) => _serial(() async {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        final String? raw = prefs.getString(_applicationsKey);
        if (raw != null) {
          final List<dynamic> rows = (jsonDecode(raw) as List<dynamic>)
              .where((dynamic row) =>
                  (row as Map<String, dynamic>)['id'] != id)
              .toList();
          await prefs.setString(_applicationsKey, jsonEncode(rows));
        }
        final String? emailsRaw = prefs.getString(_emailsKey);
        if (emailsRaw != null) {
          final Map<String, dynamic> emails =
              jsonDecode(emailsRaw) as Map<String, dynamic>;
          emails.remove(id);
          await prefs.setString(_emailsKey, jsonEncode(emails));
        }
      });

  Future<void> saveInvite(ProviderInvite invite) => _serial(() async {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        final String? raw = prefs.getString(_invitesKey);
        final List<dynamic> rows =
            raw == null ? <dynamic>[] : jsonDecode(raw) as List<dynamic>;
        rows.removeWhere((dynamic row) =>
            (row as Map<String, dynamic>)['email'] == invite.email);
        rows.insert(0, _inviteJson(invite));
        await prefs.setString(_invitesKey, jsonEncode(rows));
      });

  /// Which grants the owner has switched on, per provider. The provider's own
  /// screens read this, so it has to outlive the app being closed.
  Future<Map<String, Set<String>>> grants() => _serial(() async {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        final String? raw = prefs.getString(_grantsKey);
        if (raw == null) return <String, Set<String>>{};
        return (jsonDecode(raw) as Map<String, dynamic>).map(
          (String key, dynamic value) => MapEntry<String, Set<String>>(
            key,
            (value as List<dynamic>).map((dynamic v) => v as String).toSet(),
          ),
        );
      });

  Future<void> saveGrants(String providerId, Set<String> grants) =>
      _serial(() async {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        final String? raw = prefs.getString(_grantsKey);
        final Map<String, dynamic> all = raw == null
            ? <String, dynamic>{}
            : jsonDecode(raw) as Map<String, dynamic>;
        all[providerId] = grants.toList();
        await prefs.setString(_grantsKey, jsonEncode(all));
      });

  /// Which branches are closed. Closing is a state, so it is kept.
  Future<Map<String, bool>> closedBranches() => _serial(() async {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        final String? raw = prefs.getString(_branchesKey);
        if (raw == null) return <String, bool>{};
        return (jsonDecode(raw) as Map<String, dynamic>).map(
            (String key, dynamic value) =>
                MapEntry<String, bool>(key, value == true));
      });

  Future<void> saveBranchClosed(String branchId, bool closed) =>
      _serial(() async {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        final String? raw = prefs.getString(_branchesKey);
        final Map<String, dynamic> all = raw == null
            ? <String, dynamic>{}
            : jsonDecode(raw) as Map<String, dynamic>;
        all[branchId] = closed;
        await prefs.setString(_branchesKey, jsonEncode(all));
      });
}
