import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('the README task-list filter invocation succeeds', () async {
    final readme = File('README.md').readAsStringSync();
    final invocation = RegExp(
      r'^dart run example/example\.dart list (.+)$',
      multiLine: true,
    ).firstMatch(readme);
    expect(
      invocation,
      isNotNull,
      reason: 'Keep the advertised filter example.',
    );
    final storage = Directory.systemTemp.createTempSync('mamba-readme-cli-');
    addTearDown(() => storage.deleteSync(recursive: true));
    final result = await Process.run(
      Platform.resolvedExecutable,
      ['run', 'example/example.dart', 'list', ...invocation![1]!.split(' ')],
      environment: {
        'TEMP': storage.path,
        'TMP': storage.path,
        'TMPDIR': storage.path,
      },
    );
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    expect(result.stdout, 'No matching tasks.');
  });
}
