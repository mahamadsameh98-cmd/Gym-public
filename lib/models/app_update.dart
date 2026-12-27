/// A newer build the app can point the member at.
///
/// Nothing here is invented: an update only exists when a source returns one.
/// The version is compared by its integer code, which is what Android uses.
class AppUpdate {
  const AppUpdate({
    required this.versionName,
    required this.versionCode,
    required this.url,
    required this.fromStore,
    this.notes = '',
  });

  final String versionName;
  final int versionCode;

  /// The store listing once the app is published, or the owner's download link
  /// while it is still a test build.
  final String url;

  /// True only when [url] is a store listing. A test build is not one.
  final bool fromStore;
  final String notes;

  bool isNewerThan(int currentCode) => versionCode > currentCode;

  /// A link is only usable when it is https. Anything else is refused rather
  /// than handed to the platform opener.
  bool get linkUsable => url.startsWith('https://');
}
