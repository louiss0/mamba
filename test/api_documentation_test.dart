import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('public API doc-comment examples compile and run', () async {
    final examples = <String>[];
    for (final file in Directory('lib').listSync().whereType<File>().where(
      (file) => file.path.endsWith('.dart'),
    )) {
      final comments = RegExp(r'^\s*/// ?(.*)$', multiLine: true)
          .allMatches(file.readAsStringSync())
          .map((match) => match[1]!)
          .join('\n');
      examples.addAll(
        RegExp(
          r'^```dart\r?\n(.*?)^```',
          multiLine: true,
          dotAll: true,
        ).allMatches(comments).map((match) => match[1]!),
      );
    }
    expect(
      examples.length,
      greaterThanOrEqualTo(4),
      reason: 'Keep examples for typed reads, inputs, selections, and results.',
    );
    final root = Directory.systemTemp.createTempSync('mamba-api-examples-');
    addTearDown(() => root.deleteSync(recursive: true));
    final source = File('${root.path}/examples.dart');
    source.writeAsStringSync('''
import 'package:mamba/mamba.dart';
Future<void> main() async {
${examples.map((code) => '{\n$code\n}').join('\n')}
}
''');
    final result = await Process.run(Platform.resolvedExecutable, [
      '--packages=${File('.dart_tool/package_config.json').absolute.path}',
      source.path,
    ]);
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    final output = (result.stdout as String).replaceAll('\r\n', '\n');
    expect(output, contains('Dart\n'));
    expect(output, contains('tool 1.0.0\n'));
  });
}
