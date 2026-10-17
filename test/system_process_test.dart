import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

late String _processFixture;

Future<({int exitCode, String output, String errors})> _execute(
  List<String> arguments, {
  String? standardInput,
  int colorLevel = 3,
  String? standardInputLimit,
}) async {
  final process = await Process.start(
    Platform.resolvedExecutable,
    [_processFixture, ...arguments],
    workingDirectory: Directory.current.path,
    environment: {
      'MAMBA_TEST_COLOR_LEVEL': '$colorLevel',
      'MAMBA_TEST_STDIN_LIMIT': ?standardInputLimit,
    },
  );
  if (standardInput != null) process.stdin.write(standardInput);
  await process.stdin.close();

  final output = process.stdout.transform(utf8.decoder).join();
  final errors = process.stderr.transform(utf8.decoder).join();
  final exitCode = await process.exitCode;

  return (exitCode: exitCode, output: await output, errors: await errors);
}

Future<({int exitCode, String output, String errors})> _executeFile(
  File input, {
  String? standardInputLimit,
}) async {
  // Shell redirection is intentional: adding bytes to Process.stdin only tests
  // pipes, even when those bytes came from a File in the parent process.
  String quote(String value) =>
      Platform.isWindows ? '"$value"' : "'${value.replaceAll("'", "'\\''")}'";
  final command =
      '${quote(Platform.resolvedExecutable)} ${quote(_processFixture)} input < ${quote(input.path)}';
  final result = await Process.run(
    Platform.isWindows ? 'cmd.exe' : '/bin/sh',
    Platform.isWindows
        ? [
            '/d',
            '/c',
            'call %MAMBA_TEST_DART% %MAMBA_TEST_FIXTURE% input < %MAMBA_TEST_INPUT_FILE%',
          ]
        : ['-c', command],
    stdoutEncoding: utf8,
    stderrEncoding: utf8,
    environment: {
      'MAMBA_TEST_COLOR_LEVEL': '0',
      'MAMBA_TEST_STDIN_TYPE': 'true',
      'MAMBA_TEST_DART': quote(Platform.resolvedExecutable),
      'MAMBA_TEST_FIXTURE': quote(_processFixture),
      'MAMBA_TEST_INPUT_FILE': quote(input.path),
      'MAMBA_TEST_STDIN_LIMIT': ?standardInputLimit,
    },
  );
  return (
    exitCode: result.exitCode,
    output: result.stdout as String,
    errors: result.stderr as String,
  );
}

void main() {
  setUpAll(() async {
    // Compile the same executable fixture once rather than recompile its full
    // import graph for each handle/lifecycle test. Every invocation is still a
    // fresh real process with its own stdin and output/status delivery.
    final directory = Directory.systemTemp.createTempSync('mamba process ');
    addTearDown(() => directory.deleteSync(recursive: true));
    _processFixture = '${directory.path}/process_cli.dill';
    final compiled = await Process.run(Platform.resolvedExecutable, [
      'compile',
      'kernel',
      'test/fixtures/process_cli.dart',
      '-o',
      _processFixture,
    ]);
    expect(
      compiled.exitCode,
      0,
      reason: '${compiled.stdout}\n${compiled.stderr}',
    );
  });

  group('buffered standard input handles', () {
    test(
      'persistent setup completes before buffering and preRun waits for EOF',
      () async {
        final process = await Process.start(
          Platform.resolvedExecutable,
          [_processFixture, 'stdin-group', 'probe'],
          environment: {
            'MAMBA_TEST_STDIN_LIMIT': '3',
            'MAMBA_TEST_COLOR_LEVEL': '0',
          },
        );
        final lines = <String>[];
        final setup = Completer<void>();
        final output = process.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .listen((line) {
              lines.add(line);
              if (line == 'setup') setup.complete();
            });
        final done = output.asFuture<void>();
        final errors = process.stderr.transform(utf8.decoder).join();
        var inputClosed = false;
        try {
          // A read before persistent setup would deadlock this handshake.
          await setup.future.timeout(const Duration(seconds: 30));
          expect(lines, ['setup']);
          process.stdin.write('a');
          await process.stdin.flush();
          process.stdin.write('bc');
          await process.stdin.close();
          inputClosed = true;
          expect(
            await process.exitCode.timeout(const Duration(seconds: 30)),
            0,
          );
          await done.timeout(const Duration(seconds: 30));
          expect(lines, [
            'setup',
            'pre:3:ready',
            'run',
            'post',
            'persistent-post',
          ]);
          expect(await errors, isEmpty);
        } finally {
          process.kill();
          await output.cancel();
          if (!inputClosed) await process.stdin.close();
        }
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    test(
      'real overflow runs setup but skips selected preRun and all later hooks',
      () async {
        final result = await _execute(
          ['stdin-group', 'probe'],
          standardInput: 'abc',
          standardInputLimit: '2',
          colorLevel: 0,
        );
        expect(result.exitCode, 1);
        expect(result.output, 'setup\n');
        expect(result.errors, 'Standard input exceeds the limit of 2 bytes.');
      },
    );

    test(
      'controls and commands without processed-input hooks do not wait for EOF',
      () async {
        for (final args in [
          ['input', '--help'],
          ['input', '--version'],
          ['echo'],
        ]) {
          final process = await Process.start(Platform.resolvedExecutable, [
            _processFixture,
            ...args,
          ]);
          final output = process.stdout.transform(utf8.decoder).join();
          final errors = process.stderr.transform(utf8.decoder).join();
          try {
            expect(
              await process.exitCode.timeout(const Duration(seconds: 30)),
              0,
            );
            expect(await output, isNotEmpty);
            expect(await errors, isEmpty);
          } finally {
            process.kill();
            await process.stdin.close();
          }
        }
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    test(
      'interactive terminal stdin is ignored without reading',
      () async {
        final command =
            "'${Platform.resolvedExecutable}' '$_processFixture' stdin-group probe";
        final ProcessResult result;
        try {
          result = await Process.run(
            'script',
            ['-q', '-e', '-c', command, '/dev/null'],
            environment: {'MAMBA_TEST_STDIN_TYPE': 'true'},
          );
        } on ProcessException {
          markTestSkipped(
            'util-linux script is required to allocate a real PTY',
          );
          return;
        }
        expect(result.exitCode, 0);
        expect(result.stdout, contains('stdin-type:terminal'));
        expect(result.stdout, contains('pre:null:ready'));
      },
      skip: !Platform.isLinux
          ? 'Real PTY regression requires util-linux script (Linux)'
          : false,
    );

    test(
      'reads an actual redirected regular file including empty input',
      () async {
        final directory = Directory.systemTemp.createTempSync('mamba stdin ');
        addTearDown(() => directory.deleteSync(recursive: true));
        final input = File('${directory.path}/input.txt');
        for (final text in ['hello', '']) {
          input.writeAsStringSync(text);
          final result = await _executeFile(input);
          expect(result.errors, 'stdin-type:file\n');
          expect(result.exitCode, 0);
          expect(result.output, text);
        }
      },
    );

    test('file byte caps accept exact input and reject overflow', () async {
      final directory = Directory.systemTemp.createTempSync('mamba_stdin_');
      addTearDown(() => directory.deleteSync(recursive: true));
      final input = File('${directory.path}/input.txt')
        ..writeAsStringSync('hé');
      final exact = await _executeFile(input, standardInputLimit: '3');
      expect(exact.exitCode, 0);
      expect(exact.output, 'hé');
      expect(exact.errors, 'stdin-type:file\n');
      final overflow = await _executeFile(input, standardInputLimit: '2');
      expect(overflow.exitCode, 1);
      expect(overflow.output, isEmpty);
      expect(
        overflow.errors,
        'stdin-type:file\nStandard input exceeds the limit of 2 bytes.',
      );
      final unlimited = await _executeFile(
        input,
        standardInputLimit: 'unlimited',
      );
      expect(unlimited.exitCode, 0);
      expect(unlimited.output, 'hé');
    });

    test(
      'closed empty pipe is present input rather than absent input',
      () async {
        final result = await _execute(['input']);
        expect(result.exitCode, 0);
        expect(result.output, '');
        expect(result.errors, isEmpty);
      },
    );

    test(
      'pipe cap counts UTF-8 bytes and accepts exact or unlimited input',
      () async {
        for (final limit in ['3', 'unlimited']) {
          final result = await _execute(
            ['input'],
            standardInput: 'hé',
            standardInputLimit: limit,
          );
          expect(result.exitCode, 0);
          expect(result.output, 'hé');
          expect(result.errors, isEmpty);
        }
        final result = await _execute(
          ['input'],
          standardInput: 'hé',
          standardInputLimit: '2',
          colorLevel: 0,
        );
        expect(result.exitCode, 1);
        expect(result.output, isEmpty);
        expect(result.errors, 'Standard input exceeds the limit of 2 bytes.');
      },
    );
  });
  test('production execution reads piped standard input', () async {
    final result = await _execute(['input'], standardInput: 'hello');

    expect(result.exitCode, 0);
    expect(result.output, 'hello');
    expect(result.errors, isEmpty);
  });

  test('production rejects a pipe over the cap before EOF', () async {
    final process = await Process.start(
      Platform.resolvedExecutable,
      [_processFixture, 'input'],
      environment: {
        'MAMBA_TEST_COLOR_LEVEL': '0',
        'MAMBA_TEST_STDIN_LIMIT': '2',
        'MAMBA_TEST_STDIN_TYPE': 'true',
      },
    );
    final output = process.stdout.transform(utf8.decoder).join();
    final errors = process.stderr.transform(utf8.decoder).join();
    try {
      process.stdin.write('abc');
      await process.stdin.flush();
      // Do not close stdin: overflow must cancel collection without waiting for EOF.
      expect(await process.exitCode.timeout(const Duration(seconds: 15)), 1);
      expect(await output, isEmpty);
      expect(
        await errors,
        'stdin-type:pipe\nStandard input exceeds the limit of 2 bytes.',
      );
    } finally {
      process.kill();
      await process.stdin.close();
    }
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
