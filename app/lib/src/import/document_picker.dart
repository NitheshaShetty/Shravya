// Choosing a file with the phone's own picker (spec 4.2, plan 4.6). No
// storage permission: the picker gives access to the one file chosen.
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// A picked file, as a local path.
class PickedFile {
  const PickedFile(this.name, this.path, {this.temporary = false});

  /// The name the phone gives, shown to the user.
  final String name;
  final String path;

  /// True when [path] is the picker's own cache copy, which the app may
  /// move and must delete.
  final bool temporary;
}

abstract interface class DocumentPicker {
  /// The chosen file, or null when the picker was closed without one.
  Future<PickedFile?> pick();
}

/// The extensions the picker shows (where the phone allows the filter).
const pickerExtensions = ['pdf', 'docx', 'txt'];

typedef PickFiles = Future<List<PlatformFile>> Function({
  FileType type,
  List<String>? allowedExtensions,
});

Future<List<PlatformFile>> _pickFiles({
  FileType type = FileType.any,
  List<String>? allowedExtensions,
}) => FilePicker.pickFiles(type: type, allowedExtensions: allowedExtensions);

class FilePickerDocumentPicker implements DocumentPicker {
  FilePickerDocumentPicker({PickFiles pickFiles = _pickFiles, this.temp})
    : _pick = pickFiles;

  final PickFiles _pick;

  /// Where a file without a local path is copied. Default: the app's
  /// temporary folder.
  final Directory? temp;

  @override
  Future<PickedFile?> pick() async {
    final files = await _pick(
      type: FileType.custom,
      allowedExtensions: pickerExtensions,
    );
    if (files.isEmpty) return null;
    final f = files.first;
    final dir = temp ?? await getTemporaryDirectory();
    final path = f.path;
    // Android and iOS copy the file into the app's own folder and give that
    // path; a desktop gives the user's original.
    if (path != null) {
      return PickedFile(f.name, path, temporary: _insideApp(dir, path));
    }
    // Otherwise read it through the link the picker gave.
    final target = File(p.join(dir.path, 'picked-${f.hashCode}'));
    final sink = target.openWrite();
    await sink.addStream(f.readAsByteStream());
    await sink.close();
    return PickedFile(f.name, target.path, temporary: true);
  }

  /// True when [path] is inside the app's own folder: on Android the parent
  /// of the cache folder, on iOS the app container (the cache folder is
  /// `Library/Caches`, the picker uses `tmp`).
  static bool _insideApp(Directory temp, String path) {
    if (Platform.isAndroid) return p.isWithin(temp.parent.path, path);
    if (Platform.isIOS) return p.isWithin(temp.parent.parent.path, path);
    return p.isWithin(temp.path, path);
  }
}
