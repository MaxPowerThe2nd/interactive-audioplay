import 'dart:convert';
import 'dart:io';

const _jsonPath = 'assets/scenes/schiff_unterdeck/schiff_unterdeck.json';

bool _isAudioAssetPath(String value) {
  return value.contains('assets/') &&
      (value.endsWith('.mp3') || value.endsWith('.wav'));
}

void _collectAudioPaths(dynamic node, Set<String> paths) {
  if (node is String) {
    if (_isAudioAssetPath(node)) {
      paths.add(node);
    }
    return;
  }
  if (node is Map) {
    for (final value in node.values) {
      _collectAudioPaths(value, paths);
    }
    return;
  }
  if (node is List) {
    for (final item in node) {
      _collectAudioPaths(item, paths);
    }
  }
}

Future<void> main() async {
  final jsonFile = File(_jsonPath);
  if (!jsonFile.existsSync()) {
    stderr.writeln('JSON not found: $_jsonPath');
    exit(1);
  }

  final decoded = jsonDecode(await jsonFile.readAsString());
  final paths = <String>{};
  _collectAudioPaths(decoded, paths);

  final sorted = paths.toList()..sort();
  var missing = 0;
  var empty = 0;

  for (final path in sorted) {
    final file = File(path);
    if (!file.existsSync()) {
      print('❌ MISSING: $path');
      missing++;
      continue;
    }
    final size = file.lengthSync();
    if (size == 0) {
      print('⚠️ EMPTY (0 bytes): $path');
      empty++;
      continue;
    }
    print('✅ EXISTS ($size bytes): $path');
  }

  print('');
  print(
    'Summary: total=${sorted.length}, missing=$missing, empty=$empty, ok=${sorted.length - missing - empty}',
  );
}
