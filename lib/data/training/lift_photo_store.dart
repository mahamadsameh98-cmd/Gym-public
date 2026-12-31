import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// The photos of the machines, kept beside the record on this device.
///
/// A member photographs the machine he just used and the picture belongs to
/// the set he logged: it is how he remembers which of the three chest presses
/// the number came from. So the file lives in the app's own directory, named
/// after the record, and the record keeps its path. Nothing here uploads
/// anything, and a record with no photo is a complete record.
class LiftPhotoStore {
  /// [root] is the app's documents directory, or a test's temporary one.
  LiftPhotoStore({Directory? root}) : _root = root;

  final Directory? _root;

  static const String folder = 'lift-photos';

  Future<Directory> _dir() async {
    final Directory base = _root ?? await getApplicationDocumentsDirectory();
    final Directory dir = Directory('${base.path}/$folder');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Writes the picture and answers with the path the row keeps.
  ///
  /// Written to a temporary name first and renamed into place, so a write
  /// that dies halfway leaves no half a picture behind a row that says it has
  /// one.
  Future<String> save(
    String entryId,
    Uint8List bytes, {
    String extension = 'jpg',
  }) async {
    final Directory dir = await _dir();
    final File target = File('${dir.path}/$entryId.$extension');
    final File temp = File('${target.path}.part');
    await temp.writeAsBytes(bytes, flush: true);
    return (await temp.rename(target.path)).path;
  }

  Future<bool> exists(String path) => File(path).exists();

  /// Removes a picture whose row is gone. A missing file is not an error: the
  /// row is what matters, and it is already deleted.
  Future<void> delete(String path) async {
    final File file = File(path);
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } on FileSystemException {
      // Nothing to do: the picture is already not there.
    }
  }
}
