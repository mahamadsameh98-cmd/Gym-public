import 'dart:convert';
import 'dart:io';

/// The name of the city at a fix, from OpenStreetMap's Nominatim.
///
/// Free and keyless, which is why the app uses it rather than a paid geocoder:
/// one request, one name, and the member confirms it before it is stored. A
/// failure returns null and the screen says so; it never guesses a city.
class CityLookup {
  const CityLookup({this.endpoint = 'https://nominatim.openstreetmap.org'});

  final String endpoint;

  /// The city, town, village or governorate at this point, in Arabic, or null
  /// when the service did not answer or had no name there.
  Future<String?> cityAt(double lat, double lng, {required String userAgent}) async {
    final Uri uri = Uri.parse('$endpoint/reverse'
        '?format=jsonv2&zoom=10&accept-language=ar'
        '&lat=$lat&lon=$lng');
    final HttpClient client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 8);
    try {
      final HttpClientRequest request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.userAgentHeader, userAgent);
      final HttpClientResponse response = await request.close();
      if (response.statusCode != 200) {
        return null;
      }
      final String body = await response.transform(utf8.decoder).join();
      final Object? decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) {
        return null;
      }
      final Object? address = decoded['address'];
      if (address is! Map<String, dynamic>) {
        return null;
      }
      for (final String key in <String>[
        'city',
        'town',
        'village',
        'municipality',
        'state_district',
        'state',
        'country',
      ]) {
        final Object? value = address[key];
        if (value is String && value.trim().isNotEmpty) {
          return value.trim();
        }
      }
      return null;
    } on Object {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
