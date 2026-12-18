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
    final packageConfig = File('.dart_tool/package_config.json').absolute.path;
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
    }

    final harness = File('${root.path}/run_examples.dart');
    harness.writeAsStringSync(
      [
        for (var index = 0; index < examples.length; index++)
          "import 'example_$index.dart' as example$index;",
        'Future<void> main() async {',
        for (var index = 0; index < examples.length; index++) ...[
          "print('example $index');",
          'await example$index.main();',
        ],
        '}',
      ].join('\n'),
    );
    final result = await Process.run(Platform.resolvedExecutable, [
      '--packages=$packageConfig',
      harness.path,
    ]);
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    final output = (result.stdout as String).replaceAll('\r\n', '\n');
    expect(output, contains('Hello Dart!'));
    expect(output, contains('tool 1.0.0\n'));
  }, timeout: const Timeout(Duration(minutes: 5)));
}
