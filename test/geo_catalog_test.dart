// The geo seed is data, so these tests read the real files the app ships and
// check the two things a wrong seed would break: unique ids and a picker that
// finds a place by the way people type it.

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/geo/geo_catalog.dart';
import 'package:gym_reach/models/ad.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the shipped lists load with unique ids', () async {
    GeoCatalog.resetCache();
    final GeoCatalog geo = await GeoCatalog.load();
    expect(geo.countries.length, 249);
    expect(geo.regions.length, 27);
    expect(geo.regions.fold<int>(0, (int n, GeoRegion r) => n + r.cities.length),
        337);

    final Set<String> countryIds =
        geo.countries.map((GeoCountry c) => c.id).toSet();
    expect(countryIds.length, geo.countries.length);
    final Set<String> regionIds = geo.regions.map((GeoRegion r) => r.id).toSet();
    expect(regionIds.length, geo.regions.length);
    final Set<String> cityIds = <String>{};
    for (final GeoRegion r in geo.regions) {
      for (final GeoCity c in r.cities) {
        expect(cityIds.add(c.id), isTrue, reason: 'duplicate city id ${c.id}');
        expect(c.id.startsWith(r.id), isTrue,
            reason: '${c.id} does not belong to ${r.id}');
      }
    }
    // Egypt is the country the seed drills into.
    expect(geo.country('eg')?.nameAr, 'مصر');
  });

  test('a reference reads back as a name, at every depth', () async {
    GeoCatalog.resetCache();
    final GeoCatalog geo = await GeoCatalog.load();
    expect(geo.label(const GeoRef(countryId: 'eg')), 'مصر');
    expect(
        geo.label(const GeoRef(countryId: 'eg', regionId: 'cairo')),
        'القاهرة · مصر');
    final GeoRegion cairo = geo.regions.firstWhere((GeoRegion r) => r.id == 'cairo');
    final GeoCity first = cairo.cities.first;
    expect(
        geo.label(GeoRef(
            countryId: 'eg', regionId: 'cairo', cityId: first.id)),
        '${first.nameAr} · القاهرة');
    // An id that no longer resolves still says something true.
    expect(geo.label(const GeoRef(countryId: 'zz')), 'zz');
  });

  test('the picker finds a place in either script, however it is typed',
      () async {
    GeoCatalog.resetCache();
    final GeoCatalog geo = await GeoCatalog.load();

    // Arabic with the definite article missing, as people type it.
    final List<GeoMatch> giza = geo.search('جيزه');
    expect(giza.any((GeoMatch m) => m.label.startsWith('الجيزة')), isTrue);

    // Latin.
    final List<GeoMatch> cairo = geo.search('cairo');
    expect(cairo.any((GeoMatch m) => m.ref.regionId == 'cairo'), isTrue);

    // A country by its ISO code.
    expect(geo.search('eg').first.ref.countryId, 'eg');

    // A city resolves to country, governorate and city together.
    final GeoMatch city =
        geo.search('المعادي').firstWhere((GeoMatch m) => m.kind == GeoKind.city);
    expect(city.ref.countryId, 'eg');
    expect(city.ref.regionId, isNotNull);
    expect(city.ref.cityId, isNotNull);

    expect(geo.search('   '), isEmpty);
  });
}
