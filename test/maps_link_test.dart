// The branch map link: documented Maps URL, branch only, never the member.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/models/gym.dart';
import 'package:gym_reach/util/maps_link.dart';

GymBranch _branch({String address = '٤ شارع البرازيل، الزمالك', double? lat, double? lng}) =>
    GymBranch(
      id: 'iron-zamalek',
      name: 'أيرون هاوس - الزمالك',
      address: address,
      area: 'الزمالك',
      distanceKm: 1.2,
      opensAt: '06:00',
      closesAt: '23:00',
      lat: lat,
      lng: lng,
    );

void main() {
  test('a verified pin becomes a coordinate query, with no key', () {
    final Uri? uri = branchMapsUri(_branch(lat: 30.0606, lng: 31.2197));
    expect(uri, isNotNull);
    expect(uri!.scheme, 'https');
    expect(uri.host, 'www.google.com');
    expect(uri.path, '/maps/search/');
    expect(uri.queryParameters['api'], '1');
    expect(uri.queryParameters['query'], '30.060600,31.219700');
    expect(uri.toString().contains('key='), isFalse);
  });

  test('without a pin the written address is the query', () {
    final Uri? uri = branchMapsUri(_branch());
    expect(uri, isNotNull);
    expect(uri!.queryParameters['query'], contains('الزمالك'));
    expect(uri.queryParameters['query'], contains('القاهرة'));
    // No numbers that could be read as an invented coordinate.
    expect(RegExp(r'\d+\.\d+,\s*-?\d+\.\d+').hasMatch(uri.queryParameters['query']!),
        isFalse);
  });

  test('a branch with no pin and no address has no link at all', () {
    expect(branchMapsUri(_branch(address: '')), isNull);
  });

  test('the link never carries the member position', () {
    final Uri? uri = branchMapsUri(_branch(lat: 30.0606, lng: 31.2197));
    // Nothing but the branch pin and the api flag: no origin, no destination,
    // no current-location parameter of any kind.
    expect(uri!.queryParameters.keys.toSet(), <String>{'api', 'query'});
    expect(uri.toString().contains('origin'), isFalse);
    expect(uri.toString().contains('current'), isFalse);
  });

  test('a gym pin review link is the coordinate pair and nothing else', () {
    final Uri uri = coordinatesMapsUri(30.0606, 31.2197);
    expect(uri.host, 'www.google.com');
    expect(uri.queryParameters['api'], '1');
    expect(uri.queryParameters['query'], '30.060600,31.219700');
    expect(uri.toString().contains('key='), isFalse);
  });
}
