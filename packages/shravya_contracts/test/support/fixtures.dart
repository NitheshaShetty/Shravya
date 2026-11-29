import 'dart:convert';
import 'dart:io';

const examplesDir = '../../contracts/examples';
const validDir = '$examplesDir/valid';
const invalidDir = '$examplesDir/invalid';

Object? readJson(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Object?;

/// A sample document folder: manifest.json plus text/NNNN.json chunks.
class SampleFiles {
  SampleFiles(this.name, this.manifest, this.chunks);

  final String name;
  final Map<String, dynamic> manifest;
  final List<Map<String, dynamic>> chunks;

  static SampleFiles load(String dir) {
    final name = Directory(dir).uri.pathSegments
        .where((s) => s.isNotEmpty)
        .last;
    final manifest = readJson('$dir/manifest.json') as Map<String, dynamic>;
    final chunkFiles =
        Directory('$dir/text').listSync().whereType<File>().toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    return SampleFiles(name, manifest, [
      for (final f in chunkFiles) readJson(f.path) as Map<String, dynamic>,
    ]);
  }
}

/// Every valid sample document, keyed by folder name (for example pdf-sample).
Map<String, SampleFiles> validSamples() => {
  for (final d in Directory(validDir).listSync().whereType<Directory>())
    if (File('${d.path}/manifest.json').existsSync())
      SampleFiles.load(d.path).name: SampleFiles.load(d.path),
};

/// Files in [dir] named `<sample>.<case>.json`, as (sample, case, json).
List<(String, String, Map<String, dynamic>)> prefixedFiles(String dir) {
  final files = Directory(dir).listSync().whereType<File>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  return [
    for (final f in files)
      if (f.path.endsWith('.json'))
        (
          f.uri.pathSegments.last.split('.').first,
          f.uri.pathSegments.last.split('.')[1],
          readJson(f.path) as Map<String, dynamic>,
        ),
  ];
}
