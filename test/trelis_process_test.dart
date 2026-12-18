import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

late String _fixtureKernel;

Future<({int exitCode, String output, String errors})> runTrelisFixture(
  String scenario, {
  String input = '',
}) async {
  final process = await Process.start(Platform.resolvedExecutable, [
    _fixtureKernel,
    scenario,
  ]);
  process.stdin.write(input);
  await process.stdin.close();
  final output = process.stdout.transform(utf8.decoder).join();
  final errors = process.stderr.transform(utf8.decoder).join();
  final code = await process.exitCode.timeout(
    const Duration(seconds: 15),
    onTimeout: () {
      process.kill();
      throw StateError('Trelis fixture did not exit.');
    },
  );
  return (exitCode: code, output: await output, errors: await errors);
}

void main() {
  setUpAll(() async {
    final directory = await Directory.systemTemp.createTemp(
      'mamba-trelis-fixture-',
    );
    addTearDown(() => directory.delete(recursive: true));
    _fixtureKernel = '${directory.path}/trelis_terminal.dill';
    final compilation = await Process.run(Platform.resolvedExecutable, [
      'compile',
      'kernel',
      'test/fixtures/trelis_terminal.dart',
      '-o',
      _fixtureKernel,
    ]).timeout(const Duration(minutes: 1));
    expect(
      compilation.exitCode,
      0,
      reason: 'Trelis fixture compilation failed: ${compilation.stderr}',
    );
  });

  test(
    'create fails on closed input instead of accepting a setup default',
    () async {
      final result = await runTrelisFixture('create');
      expect(result.exitCode, 1);
      expect(result.output, contains('No input available'));
      expect(result.errors, isEmpty);
    },
  );

  test('create rejects closed input at the Git confirmation', () async {
    final result = await runTrelisFixture('create', input: 'n\n');
    expect(result.exitCode, 1);
    expect(result.output, contains('Initialize a Git repository?'));
    expect(result.output, contains('No input available'));
    expect(result.errors, isEmpty);
  });

  test('Trelis setup consumes exactly two confirmation answers', () async {
    final result = await runTrelisFixture('create', input: 'n\ny\n');
    expect(result.exitCode, 0);
    expect(
      result.output,
      contains(
        'TRELIS_RESULT={"description":"This is a CLI app","install":false,"git":true}',
      ),
    );
    expect(result.errors, isEmpty);
  });

  test('Trelis setup accepts Windows CRLF piped answers', () async {
    final result = await runTrelisFixture('create', input: 'n\r\ny\r\n');
    expect(result.exitCode, 0);
    expect(
      result.output,
      contains(
        'TRELIS_RESULT={"description":"This is a CLI app","install":false,"git":true}',
      ),
    );
    expect(result.errors, isEmpty);
  });

  test(
    'create uses a custom description without reading it from input',
    () async {
      final result = await runTrelisFixture('create-custom', input: 'n\ny\n');
      expect(result.exitCode, 0);
      expect(
        result.output,
        contains(
          'TRELIS_RESULT={"description":"Custom description","install":false,"git":true}',
        ),
      );
      expect(result.output, isNot(contains('Short description')));
      expect(result.errors, isEmpty);
    },
  );

  test('create preserves both defaults through piped bare Enter', () async {
    final result = await runTrelisFixture('create', input: '\n\n');
    expect(result.exitCode, 0);
    expect(
      result.output,
      contains(
        'TRELIS_RESULT={"description":"This is a CLI app","install":true,"git":false}',
      ),
    );
    expect(result.errors, isEmpty);
  });

  test('create can install dependencies without initializing Git', () async {
    final result = await runTrelisFixture('create', input: 'y\nn\n');
    expect(result.exitCode, 0);
    expect(
      result.output,
      contains(
        'TRELIS_RESULT={"description":"This is a CLI app","install":true,"git":false}',
      ),
    );
    expect(result.errors, isEmpty);
  });

  test('create with setup flags succeeds even with closed input', () async {
    final result = await runTrelisFixture('create-flags');
    expect(result.exitCode, 0);
    expect(
      result.output,
      contains(
        'TRELIS_RESULT={"description":"This is a CLI app","install":true,"git":true}',
      ),
    );
    expect(result.output, isNot(contains('Short description')));
    expect(result.output, isNot(contains('Install dependencies?')));
    expect(result.output, isNot(contains('Initialize a Git repository?')));
    expect(result.errors, isEmpty);
  });

  test('default text input returns an accepted piped answer', () async {
    final result = await runTrelisFixture('input', input: 'probe\n');
    expect(result.exitCode, 0);
    expect(result.output, contains('TRELIS_RESULT="probe"'));
    expect(result.errors, isEmpty);
  });

  test('a small trailing piped input does not prevent process exit', () async {
    final result = await runTrelisFixture('input', input: 'probe\ntrailing\n');
    expect(result.exitCode, 0);
    expect(result.output, contains('TRELIS_RESULT="probe"'));
    expect(result.errors, isEmpty);
  });

  test('separate default themes consume sequential piped answers', () async {
    final result = await runTrelisFixture('inputs', input: 'first\nsecond\n');
    expect(result.exitCode, 0);
    expect(result.output, contains('TRELIS_RESULT=["first","second"]'));
    expect(result.errors, isEmpty);
  });

  for (final (scenario, expected) in [
    ('spinner', '17'),
    ('spinner-error', '"work failed"'),
  ]) {
    test('native $scenario lets the process exit', () async {
      final result = await runTrelisFixture(scenario);
      expect(result.exitCode, 0);
      expect(result.errors, isEmpty);
      expect(result.output, contains('TRELIS_RESULT=$expected'));
    });
  }
}
