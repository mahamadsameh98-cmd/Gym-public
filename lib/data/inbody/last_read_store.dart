import 'package:shared_preferences/shared_preferences.dart';

/// The text of the last InBody read, kept on the device.
///
/// It is not a record and nothing depends on it: it exists so a wrong reading
/// can be traced back to what the camera actually saw. It is shown only behind
/// a long press on the version line on «حسابي», which is a line nobody taps,
/// so a member never meets it and a screenshot of it is enough to diagnose a
/// bad read.
class LastReadStore {
  const LastReadStore();

  static const String _key = 'gymreach.inbody.lastRead.v1';

  Future<void> save(String text) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, text);
  }

  /// The words and boxes of the last read, as JSON, with the size of the
  /// picture they came from. A member can send this back, which is the only
  /// way anyone sees the phone's real grouping: no build machine can run the
  /// phone's reader.
  static const String _dumpKey = 'gymreach.inbody.lastReadDump.v1';

  Future<void> saveDump(String json) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_dumpKey, json);
  }

  Future<String?> readDump() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? json = prefs.getString(_dumpKey);
    if (json == null || json.trim().isEmpty) {
      return null;
    }
    return json;
  }

  Future<String?> read() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? text = prefs.getString(_key);
    if (text == null || text.trim().isEmpty) {
      return null;
    }
    return text;
  }
}
