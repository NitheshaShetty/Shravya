// Voice packs on the phone (ST-29 plan 3.2): `voices/<pack>/` in the
// app's support folder. A pack counts only when every file is there at its
// full size (downloads are checked before they are renamed into place).
import 'dart:io';

import 'catalog.dart';

class PackStore {
  PackStore(this.root);

  /// The `voices` folder.
  final Directory root;

  Directory dir(Pack pack) => Directory('${root.path}/${pack.id}');

  File file(Pack pack, PackFile f) => File('${dir(pack).path}/${f.name}');

  bool installed(Pack pack) {
    for (final f in pack.files) {
      final file = this.file(pack, f);
      if (!file.existsSync() || file.lengthSync() != f.size) return false;
    }
    return true;
  }

  /// The space the pack's folder takes, partial downloads included.
  int used(Pack pack) {
    final d = dir(pack);
    if (!d.existsSync()) return 0;
    var n = 0;
    for (final e in d.listSync()) {
      if (e is File) n += e.lengthSync();
    }
    return n;
  }

  Future<void> remove(Pack pack) async {
    final d = dir(pack);
    if (d.existsSync()) await d.delete(recursive: true);
  }
}
