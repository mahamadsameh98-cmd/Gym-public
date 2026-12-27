import 'package:geolocator/geolocator.dart';

/// One fix from the device, or null when the member refused or nothing came.
///
/// A single read, at the moment he agrees to it. Nothing here watches the
/// position or keeps a history.
abstract class DeviceLocation {
  Future<({double lat, double lng})?> currentFix();

  /// Why the last [currentFix] came back empty, when it did. The screens say
  /// which of the reasons it was instead of one vague sentence: a phone with
  /// location switched off is a different fix from a refused permission.
  LocationProblem? get lastProblem;
}

/// What stopped a fix. Null means it worked.
enum LocationProblem {
  /// The phone's location service is switched off.
  serviceOff,

  /// The member refused the system prompt just now.
  refused,

  /// Refused before, and Android will not ask again from the app.
  refusedForever,

  /// Permission was granted but no fix arrived in time.
  noFix,
}

/// The real one: ask for permission when the member agrees, then take one fix.
class GeolocatorDeviceLocation implements DeviceLocation {
  GeolocatorDeviceLocation();

  LocationProblem? _lastProblem;

  @override
  LocationProblem? get lastProblem => _lastProblem;

  @override
  Future<({double lat, double lng})?> currentFix() async {
    _lastProblem = null;
    try {
      // The permission is asked for first. It used to be asked only after the
      // phone reported its location service on, so a member whose service was
      // off never saw the Android prompt at all and the button looked dead.
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        _lastProblem = LocationProblem.refusedForever;
        return null;
      }
      if (permission == LocationPermission.denied) {
        _lastProblem = LocationProblem.refused;
        return null;
      }
      if (!await Geolocator.isLocationServiceEnabled()) {
        _lastProblem = LocationProblem.serviceOff;
        return null;
      }
      final Position fix = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 12),
        ),
      );
      return (lat: fix.latitude, lng: fix.longitude);
    } on Exception {
      // No fix arrived: the member's typed area is what the app falls back to.
      _lastProblem = LocationProblem.noFix;
      return null;
    }
  }
}

/// No device, no fix. Used by tests and by the preview harness.
class NoDeviceLocation implements DeviceLocation {
  const NoDeviceLocation();

  @override
  LocationProblem? get lastProblem => LocationProblem.serviceOff;

  @override
  Future<({double lat, double lng})?> currentFix() async => null;
}

/// A fixed point, for previews that need to show the ranked list.
class FixedDeviceLocation implements DeviceLocation {
  const FixedDeviceLocation(this.lat, this.lng);

  final double lat;
  final double lng;

  @override
  LocationProblem? get lastProblem => null;

  @override
  Future<({double lat, double lng})?> currentFix() async => (lat: lat, lng: lng);
}
