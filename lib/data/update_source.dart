import '../models/app_update.dart';

/// Where a newer version would come from. No verified source exists yet, so the
/// app ships with the one below that answers "nothing newer", and the notice
/// never appears.
abstract class UpdateSource {
  Future<AppUpdate?> check();
}

class NoUpdateSource implements UpdateSource {
  const NoUpdateSource();
  @override
  Future<AppUpdate?> check() async => null;
}
