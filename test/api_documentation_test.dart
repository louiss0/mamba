import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('public API doc-comment examples compile and run', () async {
    final examples = <({String library, String code})>[];
    for (final file in Directory('lib').listSync().whereType<File>().where(
      (file) => file.path.endsWith('.dart'),
    )) {
      final comments = RegExp(r'^\s*/// ?(.*)$', multiLine: true)
          .allMatches(file.readAsStringSync())
          .map((match) => match[1]!)
          .join('\n');
      for (final block in RegExp(
        r'^```dart\r?\n(.*?)^```',
        multiLine: true,
        dotAll: true,
      ).allMatches(comments)) {
        examples.add((library: file.uri.pathSegments.last, code: block[1]!));
      }
    }
    expect(
      examples.length,
      greaterThanOrEqualTo(4),
      reason: 'Keep examples for commands, inputs, selections, and results.',
    );
    final root = Directory.systemTemp.createTempSync('mamba-api-examples-');
    addTearDown(() => root.deleteSync(recursive: true));
    final outputs = <String>[];
    for (final (index, example) in examples.indexed) {
      final source = File('${root.path}/example_$index.dart');
      // Complete programs carry their own imports. Fragments get the main API
      // plus their declaring library: optional APIs require dedicated imports.
      source.writeAsStringSync(
        RegExp(r'\bmain\s*\(').hasMatch(example.code)
            ? example.code
            : '''
import 'package:mamba/mamba.dart';
import 'package:mamba/${example.library}';
Future<void> main() async {
${example.code}
}
''',
      );
      final result = await Process.run(Platform.resolvedExecutable, [
        '--packages=${File('.dart_tool/package_config.json').absolute.path}',
        source.path,
      ]);
      expect(
        result.exitCode,
        0,
        reason: '${example.library}: ${result.stdout}\n${result.stderr}',
      );
      outputs.add((result.stdout as String).replaceAll('\r\n', '\n'));
    }
    final output = outputs.join('\n');
    expect(output, contains('Hello Dart!'));
    expect(output, contains('tool 1.0.0\n'));
  }, timeout: const Timeout(Duration(minutes: 2)));
}
