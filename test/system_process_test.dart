import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

Future<({int exitCode, String output, String errors})> _execute(
  List<String> arguments, {
  String? standardInput,
  int colorLevel = 3,
}) async {
  final process = await Process.start(
    Platform.resolvedExecutable,
    ['run', 'test/fixtures/process_cli.dart', ...arguments],
    workingDirectory: Directory.current.path,
    environment: {'MAMBA_TEST_COLOR_LEVEL': '$colorLevel'},
  );
  if (standardInput != null) process.stdin.write(standardInput);
  await process.stdin.close();

  final output = process.stdout.transform(utf8.decoder).join();
  final errors = process.stderr.transform(utf8.decoder).join();
  final exitCode = await process.exitCode;

  return (exitCode: exitCode, output: await output, errors: await errors);
}

void main() {
  test('production execution reads piped standard input', () async {
    final result = await _execute(['input'], standardInput: 'hello');

    expect(result.exitCode, 0);
    expect(result.output, 'hello');
    expect(result.errors, isEmpty);
  });

  test('production execution reports failures', () async {
    final result = await _execute(['fail']);

    expect(result.exitCode, 7);
    expect(result.output, isEmpty);
    expect(result.errors, '\u001b[31mprocess failed\u001b[39m');
  });

  test(
    'production diagnostics stay plain when Chalk color is disabled',
    () async {
      final result = await _execute(['fail'], colorLevel: 0);

      expect(result.exitCode, 7);
      expect(result.output, isEmpty);
      expect(result.errors, 'process failed');
    },
  );

  test('production execution colors parse failures too', () async {
    final result = await _execute(['missing']);

    expect(result.exitCode, 1);
    expect(result.output, isEmpty);
    expect(result.errors, startsWith('\u001b[31m'));
    expect(result.errors, contains('missing'));
    expect(result.errors, endsWith('\u001b[39m'));
  });

  test('production execution leaves successful null output silent', () async {
    final result = await _execute(['silent']);

    expect(result.exitCode, 0);
    expect(result.output, isEmpty);
    expect(result.errors, isEmpty);
  });

  test(
    'production execution writes the exact bytes the result carries',
    () async {
      final result = await _execute(['echo']);

      expect(result.exitCode, 0);
      expect(result.output, 'line one\nline two');
      expect(result.errors, isEmpty);
    },
  );

  test('production execution writes error bytes without a newline', () async {
    final result = await _execute(['error-text']);

    expect(result.exitCode, 9);
    expect(result.output, isEmpty);
    expect(result.errors, '\u001b[31merror text\u001b[39m');
  });

  test('production execution writes every byte of UTF-8 output', () async {
    final result = await _execute(['unicode']);

    expect(result.exitCode, 0);
    expect(result.output, 'héllo — ünïcode ☃');
  });

  test('production execution skips post-hooks after a run failure', () async {
    final result = await _execute(['run-fails']);

    expect(result.exitCode, 7);
    expect(result.output, isEmpty);
    expect(result.errors, '\u001b[31mrun failed\u001b[39m');
  });

  test('production execution reports postRun failure and skips persistent post-hooks', () async {
    final result = await _execute(['post-group', 'post-fails']);

    expect(result.exitCode, 5);
    expect(result.output, 'output');
    expect(result.errors, '\u001b[31mcommand post failed\u001b[39m');
  });
}
