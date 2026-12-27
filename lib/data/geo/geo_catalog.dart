// The geo ids an ad targets, and the names a person reads.
//
// The lists are generated files under assets/geo: countries by ISO 3166-1,
// and Egypt down to city. Nothing here invents an id. A GeoRef stores only
// ids, so a name can be corrected in the data without touching an ad.

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../../models/ad.dart';
import '../../util/arabic_search.dart';

class GeoCountry {
  const GeoCountry({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.iso2,
    required this.iso3,
  });

  final String id;
  final String nameAr;
  final String nameEn;
  final String iso2;
  final String iso3;

  factory GeoCountry.fromJson(Map<String, dynamic> j) => GeoCountry(
        id: (j['id'] ?? '') as String,
        nameAr: (j['nameAr'] ?? '') as String,
        nameEn: (j['nameEn'] ?? '') as String,
        iso2: (j['iso2'] ?? '') as String,
        iso3: (j['iso3'] ?? '') as String,
      );
}

class GeoCity {
  const GeoCity({required this.id, required this.nameAr, required this.nameEn});

  final String id;
  final String nameAr;
  final String nameEn;

  factory GeoCity.fromJson(Map<String, dynamic> j) => GeoCity(
        id: (j['id'] ?? '') as String,
        nameAr: (j['nameAr'] ?? '') as String,
        nameEn: (j['nameEn'] ?? '') as String,
      );
}

class GeoRegion {
  const GeoRegion({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.cities,
  });

  final String id;
  final String nameAr;
  final String nameEn;
  final List<GeoCity> cities;

  factory GeoRegion.fromJson(Map<String, dynamic> j) => GeoRegion(
        id: (j['id'] ?? '') as String,
        nameAr: (j['nameAr'] ?? '') as String,
        nameEn: (j['nameEn'] ?? '') as String,
        cities: ((j['cities'] ?? const <dynamic>[]) as List<dynamic>)
            .map((dynamic e) => GeoCity.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

/// One thing the picker found: a country, a governorate or a city.
class GeoMatch {
  const GeoMatch({required this.ref, required this.label, required this.kind});

  final GeoRef ref;
  final String label;
  final GeoKind kind;
}

enum GeoKind { country, region, city }

class GeoCatalog {
  GeoCatalog({required this.countries, required this.regions});

  final List<GeoCountry> countries;

  /// Egypt's governorates, in the official order the file carries.
  final List<GeoRegion> regions;

  /// Only Egypt is drilled past the country in the seed, so this is where the
  /// second level lives. Adding another country is a data change.
  static const String egyptCountryId = 'eg';

  static GeoCatalog? _cached;

  static Future<GeoCatalog> load() async {
    final GeoCatalog? hit = _cached;
    if (hit != null) {
      return hit;
    }
    final Map<String, dynamic> countryJson =
        jsonDecode(await rootBundle.loadString('assets/geo/countries.json'))
            as Map<String, dynamic>;
    final Map<String, dynamic> egyptJson =
        jsonDecode(await rootBundle.loadString('assets/geo/egypt.json'))
            as Map<String, dynamic>;
    final GeoCatalog built = GeoCatalog(
      countries: (countryJson['countries'] as List<dynamic>)
          .map((dynamic e) => GeoCountry.fromJson(e as Map<String, dynamic>))
          .toList(),
      regions: (egyptJson['governorates'] as List<dynamic>)
          .map((dynamic e) => GeoRegion.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
    _cached = built;
    return built;
  }

  /// Test seam: drop the loaded copy so a test starts from the files again.
  static void resetCache() => _cached = null;

  GeoCountry? country(String id) {
    for (final GeoCountry c in countries) {
      if (c.id == id) {
        return c;
      }
    }
    return null;
  }

  List<GeoRegion> regionsOf(String countryId) =>
      countryId == egyptCountryId ? regions : const <GeoRegion>[];

  GeoRegion? region(String countryId, String regionId) {
    for (final GeoRegion r in regionsOf(countryId)) {
      if (r.id == regionId) {
        return r;
      }
    }
    return null;
  }

  GeoCity? city(String countryId, String regionId, String cityId) {
    for (final GeoCity c in region(countryId, regionId)?.cities ?? const <GeoCity>[]) {
      if (c.id == cityId) {
        return c;
      }
    }
    return null;
  }

  /// What a person reads for a stored reference. A reference whose ids no
  /// longer resolve still says something true: the country name, or the id.
  String label(GeoRef ref) {
    final GeoCountry? c = country(ref.countryId);
    final String countryName = c?.nameAr ?? ref.countryId;
    final String? regionId = ref.regionId;
    if (regionId == null) {
      return countryName;
    }
    final GeoRegion? r = region(ref.countryId, regionId);
    final String regionName = r?.nameAr ?? regionId;
    final String? cityId = ref.cityId;
    if (cityId == null) {
      return '$regionName · $countryName';
    }
    final GeoCity? ci = city(ref.countryId, regionId, cityId);
    return '${ci?.nameAr ?? cityId} · $regionName';
  }

  /// The picker's search: Arabic through the same normaliser the people
  /// search uses, so «الجيزه» finds «الجيزة», and Latin through a lower-case
  /// match so «cairo» finds القاهرة.
  List<GeoMatch> search(String query, {int limit = 25}) {
    final String q = query.trim();
    if (q.isEmpty) {
      return const <GeoMatch>[];
    }
    final String qNorm = normalizeArabic(q);
    final String qLower = q.toLowerCase();
    bool hitAr(String ar) => arabicMatches(ar, q) || normalizeArabic(ar).contains(qNorm);
    bool hitEn(String en) => en.toLowerCase().contains(qLower);

    final List<GeoMatch> out = <GeoMatch>[];
    // An exact id or an exact name is what the person meant, so it comes
    // first; a country whose Latin name merely contains the letters does not
    // outrank it.
    int score(String id, String ar, String en) {
      final String arN = normalizeArabic(ar);
      if (id.toLowerCase() == qLower || arN == qNorm || en.toLowerCase() == qLower) {
        return 0;
      }
      if (arN.startsWith(qNorm) || en.toLowerCase().startsWith(qLower)) {
        return 1;
      }
      return 2;
    }

    final Map<GeoMatch, int> ranks = <GeoMatch, int>{};
    void add(GeoMatch m, int rank) {
      out.add(m);
      ranks[m] = rank;
    }

    for (final GeoCountry c in countries) {
      if (out.length >= limit) {
        break;
      }
      if (hitAr(c.nameAr) || hitEn(c.nameEn) || c.iso2.toLowerCase() == qLower) {
        add(
            GeoMatch(
              ref: GeoRef(countryId: c.id),
              label: c.nameAr,
              kind: GeoKind.country,
            ),
            score(c.id, c.nameAr, c.nameEn));
      }
    }
    for (final GeoRegion r in regions) {
      if (out.length >= limit) {
        break;
      }
      if (hitAr(r.nameAr) || hitEn(r.nameEn)) {
        add(
            GeoMatch(
              ref: GeoRef(countryId: egyptCountryId, regionId: r.id),
              label: '${r.nameAr} · مصر',
              kind: GeoKind.region,
            ),
            score(r.id, r.nameAr, r.nameEn));
      }
    }
    for (final GeoRegion r in regions) {
      for (final GeoCity ci in r.cities) {
        if (out.length >= limit) {
          break;
        }
        if (hitAr(ci.nameAr) || hitEn(ci.nameEn)) {
          add(
              GeoMatch(
                ref: GeoRef(
                    countryId: egyptCountryId, regionId: r.id, cityId: ci.id),
                label: '${ci.nameAr} · ${r.nameAr}',
                kind: GeoKind.city,
              ),
              score(ci.id, ci.nameAr, ci.nameEn));
        }
      }
    }
    // Stable within a rank: the file's own order (alphabetical in Arabic,
    // CAPMAS order for governorates) is what a person expects to see.
    final List<GeoMatch> ranked = List<GeoMatch>.of(out);
    ranked.sort((GeoMatch a, GeoMatch b) {
      final int ra = ranks[a] ?? 2;
      final int rb = ranks[b] ?? 2;
      if (ra != rb) {
        return ra.compareTo(rb);
      }
      return out.indexOf(a).compareTo(out.indexOf(b));
    });
    return ranked;
  }
}
