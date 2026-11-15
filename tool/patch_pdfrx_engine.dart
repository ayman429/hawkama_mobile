// Patches pdfrx_engine nullable PdfFileCache access that fails on Codemagic.
// Safe to re-run. Usage: dart run tool/patch_pdfrx_engine.dart
import 'dart:io';

void main() {
  final home = Platform.environment['HOME'] ??
      Platform.environment['USERPROFILE'] ??
      '';
  final pubCache = Platform.environment['PUB_CACHE'] ??
      (Platform.isWindows
          ? '$home${Platform.pathSeparator}AppData${Platform.pathSeparator}Local${Platform.pathSeparator}Pub${Platform.pathSeparator}Cache'
          : '$home${Platform.pathSeparator}.pub-cache');

  final roots = <String>[
    '$pubCache${Platform.pathSeparator}hosted${Platform.pathSeparator}pub.dev',
    if (home.isNotEmpty)
      '$home${Platform.pathSeparator}.pub-cache${Platform.pathSeparator}hosted${Platform.pathSeparator}pub.dev',
  ];

  const needle =
      'final readEnd = min(p + size, (blockId + 1) * cache.blockSize);';
  const replacement = '''
final fileCache = cache!;
          final readEnd = min(p + size, (blockId + 1) * fileCache.blockSize);''';

  var patched = 0;
  for (final rootPath in roots) {
    final root = Directory(rootPath);
    if (!root.existsSync()) continue;

    for (final entity in root.listSync()) {
      if (entity is! Directory) continue;
      if (!entity.path.contains('pdfrx_engine-')) continue;

      final file = File(
        '${entity.path}${Platform.pathSeparator}lib${Platform.pathSeparator}src${Platform.pathSeparator}native${Platform.pathSeparator}pdf_file_cache.dart',
      );
      if (!file.existsSync()) continue;

      var text = file.readAsStringSync();
      if (text.contains('final fileCache = cache!;') &&
          text.contains('fileCache.blockSize')) {
        stdout.writeln('Already patched: ${file.path}');
        continue;
      }
      if (!text.contains(needle)) {
        stdout.writeln('Pattern not found (skip): ${file.path}');
        continue;
      }

      text = text.replaceFirst(needle, replacement);
      text = text.replaceFirst(
        'await cache.read(buffer, bufferPosition, p, sizeToRead);',
        'await fileCache.read(buffer, bufferPosition, p, sizeToRead);',
      );
      file.writeAsStringSync(text);
      stdout.writeln('Patched: ${file.path}');
      patched++;
    }
  }

  if (patched == 0) {
    stderr.writeln(
      'WARNING: no pdfrx_engine pdf_file_cache.dart was patched. '
      'Run flutter pub get first.',
    );
  } else {
    stdout.writeln('Patched $patched file(s).');
  }
}
