import '../models/gym.dart';

/// A Google Maps link for one branch, built the documented way.
///
/// Google's Maps URLs take no API key and cost nothing: the link opens the
/// Maps app on the phone or the Maps site, and Google resolves the place. The
/// link carries the branch and nothing else - never the member's own position,
/// because a link that leaves the app should not hand his location to anyone.
///
/// A verified pin is used when there is one. Without it the link falls back to
/// the branch's written address, which Maps resolves itself. If there is
/// neither, there is no link: a pin is never invented.
Uri? branchMapsUri(GymBranch branch) {
  if (branch.hasVerifiedPin) {
    return Uri.https('www.google.com', '/maps/search/', <String, String>{
      'api': '1',
      'query': '${branch.lat!.toStringAsFixed(6)},'
          '${branch.lng!.toStringAsFixed(6)}',
    });
  }
  // The branch's own written address, and the city to disambiguate it. The
  // area alone is not used: a link that drops the member in the neighbourhood
  // instead of at the gym is a guess dressed as an answer.
  final String written = branch.address.trim();
  if (written.isEmpty) {
    return null;
  }
  final String address = '$written, القاهرة';
  return Uri.https('www.google.com', '/maps/search/', <String, String>{
    'api': '1',
    'query': address,
  });
}

/// A Maps link for a coordinate pair that somebody has confirmed, used when a
/// gym reviews the pin it typed on its own application. No key, no charge, and
/// again nothing about the member in it.
Uri coordinatesMapsUri(double lat, double lng) =>
    Uri.https('www.google.com', '/maps/search/', <String, String>{
      'api': '1',
      'query': '${lat.toStringAsFixed(6)},${lng.toStringAsFixed(6)}',
    });
