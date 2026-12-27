import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// The words on a provider's own page: his name, his short line, his bio.
///
/// A provider edits these in place on his profile, and the same values are what
/// a member reads on that profile afterwards: one record, read by both, so the
/// page he edits is the page they see.
class ProviderText {
  const ProviderText({this.name, this.headline, this.bio, this.tags});

  final String? name;
  final String? headline;
  final String? bio;

  /// The chips on his page: what he works on. Null means he has never changed
  /// them, so the seeded record's chips stand.
  final List<String>? tags;

  bool get isEmpty =>
      name == null && headline == null && bio == null && tags == null;

  ProviderText merge(ProviderText? other) {
    if (other == null) {
      return this;
    }
    return ProviderText(
      name: other.name ?? name,
      headline: other.headline ?? headline,
      bio: other.bio ?? bio,
      tags: other.tags ?? tags,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        if (name != null) 'name': name,
        if (headline != null) 'headline': headline,
        if (bio != null) 'bio': bio,
        if (tags != null) 'tags': tags,
      };

  static ProviderText fromJson(Object? json) {
    if (json is! Map) {
      return const ProviderText();
    }
    final Object? name = json['name'];
    final Object? headline = json['headline'];
    final Object? bio = json['bio'];
    final Object? tags = json['tags'];
    return ProviderText(
      name: name is String ? name : null,
      headline: headline is String ? headline : null,
      bio: bio is String ? bio : null,
      tags: tags is List
          ? <String>[
              for (final Object? tag in tags)
                if (tag is String) tag,
            ]
          : null,
    );
  }
}

abstract class ProviderTextStore {
  Future<ProviderText> read(String providerId);

  Future<void> write(String providerId, ProviderText text);
}

class MemoryProviderTextStore implements ProviderTextStore {
  final Map<String, ProviderText> rows = <String, ProviderText>{};

  @override
  Future<ProviderText> read(String providerId) async =>
      rows[providerId] ?? const ProviderText();

  @override
  Future<void> write(String providerId, ProviderText text) async =>
      rows[providerId] = text;
}

class PrefsProviderTextStore implements ProviderTextStore {
  static const String _key = 'gymreach.provider.text.v1';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<Map<String, dynamic>> _all() async {
    final SharedPreferences prefs = await _prefs;
    final String? raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) {
      return <String, dynamic>{};
    }
    try {
      final Object? decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } on FormatException {
      return <String, dynamic>{};
    }
  }

  @override
  Future<ProviderText> read(String providerId) async {
    final Map<String, dynamic> all = await _all();
    return ProviderText.fromJson(all[providerId]);
  }

  @override
  Future<void> write(String providerId, ProviderText text) async {
    final Map<String, dynamic> all = await _all();
    all[providerId] = text.toJson();
    final SharedPreferences prefs = await _prefs;
    await prefs.setString(_key, jsonEncode(all));
  }
}
