// The door the application screens use.
//
// With Firebase up an application is a document the applicant writes and the
// admin decides on. Without it (a widget test, the preview harness) it goes to
// the demo client, so the screens can be rendered and driven with no database.

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../models/admin_dashboard.dart';
import '../api_client.dart';
import 'applications_repository.dart';

abstract class ApplicationsStore {
  Future<String> submit({
    required ProviderKind kind,
    required String name,
    required String area,
    required String phone,
    required Map<String, String> answers,
    String note,
    double? lat,
    double? lng,
  });

  /// The queue: what is still waiting, oldest first.
  Stream<List<ProviderApplication>> watchPending();

  Future<void> decide(String applicationId, {required bool approve});

  static ApplicationsStore forApp(ApiClient api) => Firebase.apps.isEmpty
      ? DemoApplicationsStore(api)
      : FirestoreApplicationsStore();
}

class FirestoreApplicationsStore implements ApplicationsStore {
  FirestoreApplicationsStore({ApplicationsRepository? repository, FirebaseAuth? auth})
      : _repo = repository ?? ApplicationsRepository(),
        _auth = auth ?? FirebaseAuth.instance;

  final ApplicationsRepository _repo;
  final FirebaseAuth _auth;

  @override
  Future<String> submit({
    required ProviderKind kind,
    required String name,
    required String area,
    required String phone,
    required Map<String, String> answers,
    String note = '',
    double? lat,
    double? lng,
  }) async {
    final User? user = _auth.currentUser;
    if (user == null) {
      throw StateError('سجّل دخول الأول، وبعدها ابعت الطلب.');
    }
    return _repo.submit(
      uid: user.uid,
      email: user.email ?? '',
      kind: kind,
      name: name,
      area: area,
      phone: phone,
      answers: answers,
      note: note,
      lat: lat,
      lng: lng,
    );
  }

  @override
  Stream<List<ProviderApplication>> watchPending() => _repo.watchPending();

  @override
  Future<void> decide(String applicationId, {required bool approve}) =>
      _repo.decide(applicationId, approve: approve);
}

/// The demo client: the same screens, the same checks, no database.
class DemoApplicationsStore implements ApplicationsStore {
  DemoApplicationsStore(this._api);

  final ApiClient _api;

  @override
  Future<String> submit({
    required ProviderKind kind,
    required String name,
    required String area,
    required String phone,
    required Map<String, String> answers,
    String note = '',
    double? lat,
    double? lng,
  }) async {
    final ProviderApplication a = await _api.applyAsProvider(
      kind: kind,
      name: name,
      area: area,
      phone: phone,
      answers: answers,
      note: note,
      lat: lat,
      lng: lng,
    );
    return a.id;
  }

  @override
  Stream<List<ProviderApplication>> watchPending() async* {
    final AdminDashboard dash = await _api.adminDashboard();
    yield dash.applications;
  }

  @override
  Future<void> decide(String applicationId, {required bool approve}) =>
      _api.reviewApplication(applicationId: applicationId, approve: approve);
}
