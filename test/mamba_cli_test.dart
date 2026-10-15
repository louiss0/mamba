import 'dart:io';

import 'package:mamba/executor.dart';
import 'package:mamba/mamba_cli.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  group('class and service scaffolding', () {
    test('test imports safely quote eligible directory names', () async {
      final directory = _declarationPackage();
      final result =
          await Executor('tool', 'Tool.', '1.0.0', [
            ScaffoldClassCommand(directory),
          ]).fake().execute([
            'class',
            'token',
            '--directory',
            r"lib/src/bob's$cache",
            '--test',
          ]);
      expect(result, isA<MambaSuccessResult>());
      final suite = File(
        '${directory.path}/test/src/'
        r"bob's$cache/token_test.dart",
      );
      expect(suite.readAsStringSync(), contains(r'\$cache'));
    });

    test(
      'rollback failures are reported while other files are restored',
      () async {
        final directory = _declarationPackage();
        File('${directory.path}/lib/src/auth.dart')
          ..createSync(recursive: true)
          ..writeAsStringSync('const original = 1;\n');
        final suite = File('${directory.path}/test/src/auth_test.dart')
          ..createSync(recursive: true)
          ..writeAsStringSync('void main() {}\n');
        var failed = false;
        final result =
            await Executor('tool', 'Tool.', '1.0.0', [
              ScaffoldClassCommand(
                directory,
                writeFile: (file, bytes) {
                  if (failed && file.path.endsWith('auth.dart')) {
                    throw FileSystemException(
                      'cannot restore source',
                      file.path,
                    );
                  }
                  file.writeAsBytesSync(bytes);
                  if (file.path.endsWith('auth_test.dart') && !failed) {
                    failed = true;
                    throw FileSystemException('partial test write', file.path);
                  }
                },
              ),
            ]).fake().execute([
              'class',
              'token',
              'lib/src/auth.dart',
              '--append',
              '--test',
            ]);
        expect(result, isA<MambaFailureResult>());
        expect(
          (result as MambaFailureResult).message,
          allOf(
            contains('Rollback also failed'),
            contains('cannot restore source'),
          ),
        );
        expect(suite.readAsStringSync(), 'void main() {}\n');
      },
    );

    test('a partial new test write removes both newly created files', () async {
      final directory = _declarationPackage();
      final result = await Executor('tool', 'Tool.', '1.0.0', [
        ScaffoldServiceCommand(
          directory,
          writeFile: (file, bytes) {
            file.writeAsBytesSync(bytes);
            if (file.path.endsWith('_test.dart')) {
              throw FileSystemException('partial test write', file.path);
            }
          },
        ),
      ]).fake().execute(['service', 'auth', '--test']);
      expect(result, isA<MambaFailureResult>());
      expect(
        File('${directory.path}/lib/src/services/auth_service.dart')
            .existsSync(),
        isFalse,
      );
      expect(
        File('${directory.path}/test/src/services/auth_service_test.dart')
            .existsSync(),
        isFalse,
      );
    });

    test('a partial test write restores both existing files', () async {
      final directory = _declarationPackage();
      const originalSource = 'const original = 1;\n';
      const originalTest = 'void main() {}\n';
      final source = File('${directory.path}/lib/src/auth.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync(originalSource);
      final suite = File('${directory.path}/test/src/auth_test.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync(originalTest);
      var failed = false;
      final result =
          await Executor('tool', 'Tool.', '1.0.0', [
            ScaffoldClassCommand(
              directory,
              writeFile: (file, bytes) {
                file.writeAsBytesSync(bytes);
                if (file.path.endsWith('auth_test.dart') && !failed) {
                  failed = true;
                  throw FileSystemException('partial test write', file.path);
                }
              },
            ),
          ]).fake().execute([
            'class',
            'token',
            'lib/src/auth.dart',
            '--append',
            '--test',
          ]);
      expect(result, isA<MambaFailureResult>());
      expect(source.readAsStringSync(), originalSource);
      expect(suite.readAsStringSync(), originalTest);
    });

    test('append test groups share the mirrored suite and preserve trailing helpers', () async {
      final directory = _declarationPackage();
      final source = File('${directory.path}/lib/src/models/auth.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync('const original = 1;\n');
      final suite = File('${directory.path}/test/src/models/auth_test.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          'library;\nvoid main() { /* existing setup */ }\nvoid helper() { print("}"); }\n',
        );
      final executor = Executor('tool', 'Tool.', '1.0.0', [
        ScaffoldClassCommand(directory),
      ]).fake();
      for (final name in ['token', 'session']) {
        expect(
          await executor.execute([
            'class',
            name,
            'lib/src/models/auth.dart',
            '--append',
            '--test',
          ]),
          isA<MambaSuccessResult>(),
        );
      }
      final result = suite.readAsStringSync();
      expect(
        result,
        allOf([
          contains("import 'package:demo/src/models/auth.dart';"),
          contains("import 'package:test/test.dart';"),
          contains('/* existing setup */'),
          contains('group(Token,'),
          contains('group(Session,'),
          contains('void helper()'),
        ]),
      );
      expect(
        result.indexOf('group(Session,'),
        lessThan(result.indexOf('void helper()')),
      );
      expect(
        RegExp("import 'package:test/test.dart';").allMatches(result).length,
        1,
      );
      expect(
        source.readAsStringSync(),
        allOf(contains('const original = 1;'), contains('const Session();')),
      );
    });

    test(
      'append rejects invalid syntax parts and duplicate names unchanged',
      () async {
        for (final original in [
          'const Token = 1;\n',
          'void Token() {}\n',
          'class Broken {\n',
          "part 'other.dart';\n",
          'part of other;\n',
        ]) {
          final directory = _declarationPackage();
          final source = File('${directory.path}/lib/src/auth.dart')
            ..createSync(recursive: true)
            ..writeAsStringSync(original);
          final result =
              await Executor('tool', 'Tool.', '1.0.0', [
                ScaffoldClassCommand(directory),
              ]).fake().execute([
                'class',
                'token',
                'lib/src/auth.dart',
                '--append',
                '--test',
              ]);
          expect(result, isA<MambaFailureResult>());
          expect(source.readAsStringSync(), original);
          expect(Directory('${directory.path}/test').existsSync(), isFalse);
        }
      },
    );

    test(
      'failed test write restores the original appended source bytes',
      () async {
        final directory = _declarationPackage();
        const original = '// Keep this formatting.\r\nconst original=1;\r\n';
        final source = File('${directory.path}/lib/src/auth.dart')
          ..createSync(recursive: true)
          ..writeAsStringSync(original);
        File('${directory.path}/test/src')
          ..createSync(recursive: true)
          ..writeAsStringSync('blocker');
        final result =
            await Executor('tool', 'Tool.', '1.0.0', [
              ScaffoldClassCommand(directory),
            ]).fake().execute([
              'class',
              'token',
              'lib/src/auth.dart',
              '--append',
              '--test',
            ]);
        expect(result, isA<MambaFailureResult>());
        expect(source.readAsStringSync(), original);
      },
    );

    test(
      'directory links cannot bypass class reservations or service containment',
      () async {
        final directory = _declarationPackage();
        final outside = tempDirectory();
        Directory('${directory.path}/lib/src').createSync(recursive: true);
        Directory('${directory.path}/lib/components').createSync();
        if (!_directoryLink(
          '${directory.path}/lib/src/alias',
          '${directory.path}/lib/components',
        )) {
          return;
        }
        if (!_directoryLink(
          '${directory.path}/lib/src/services',
          outside.path,
        )) {
          return;
        }
        final executor = Executor('tool', 'Tool.', '1.0.0', [
          ScaffoldClassCommand(directory),
          ScaffoldServiceCommand(directory),
        ]).fake();
        expect(
          await executor.execute([
            'class',
            'token',
            '--directory',
            'lib/src/alias',
          ]),
          isA<MambaFailureResult>(),
        );
        expect(
          await executor.execute(['service', 'auth']),
          isA<MambaFailureResult>(),
        );
        expect(outside.listSync(recursive: true), isEmpty);
        expect(
          Directory('${directory.path}/lib/components').listSync(),
          isEmpty,
        );
      },
    );

    test(
      'rejects invalid names kinds and option combinations without output',
      () async {
        final directory = _declarationPackage();
        final executor = Executor('tool', 'Tool.', '1.0.0', [
          ScaffoldClassCommand(directory),
          ScaffoldServiceCommand(directory),
        ]).fake();
        for (final arguments in [
          ['class', 'BadName'],
          ['class', 'auth-token'],
          ['class', 'auth__token'],
          ['class', 'auth_'],
          ['class', '_token'],
          ['class', '2token'],
          ['class', 'token', '--kind', 'mixin'],
          ['service', 'auth', '--kind', 'final'],
          ['service', 'auth', '--directory', 'lib/src'],
          ['class', 'token', '--append'],
          ['service', 'auth', '--append'],
          ['class', 'token', 'lib/src/auth.dart'],
          [
            'class',
            'token',
            'lib/src/auth.dart',
            '--append',
            '--directory',
            'lib/src',
          ],
          ['class', 'token', 'lib/src/missing.dart', '--append'],
        ]) {
          expect(
            await executor.execute(arguments),
            isA<MambaFailureResult>(),
            reason: arguments.join(' '),
          );
        }
        expect(directory.listSync(recursive: true).whereType<File>().length, 1);
      },
    );

    test(
      'create refuses existing source and test files without overwriting',
      () async {
        final directory = _declarationPackage();
        final existingSource = File('${directory.path}/lib/src/token.dart')
          ..createSync(recursive: true)
          ..writeAsStringSync('source belongs to user');
        final existingTest =
            File('${directory.path}/test/src/services/auth_service_test.dart')
              ..createSync(recursive: true)
              ..writeAsStringSync('tests belong to user');
        final executor = Executor('tool', 'Tool.', '1.0.0', [
          ScaffoldClassCommand(directory),
          ScaffoldServiceCommand(directory),
        ]).fake();
        expect(
          await executor.execute(['class', 'token']),
          isA<MambaFailureResult>(),
        );
        expect(
          await executor.execute(['service', 'auth', '--test']),
          isA<MambaFailureResult>(),
        );
        expect(existingSource.readAsStringSync(), 'source belongs to user');
        expect(existingTest.readAsStringSync(), 'tests belong to user');
        expect(
          File('${directory.path}/lib/src/services/auth_service.dart')
              .existsSync(),
          isFalse,
        );
      },
    );

    test(
      'append enforces class and service placement and Dart extension',
      () async {
        for (final entry in [
          ('class', 'lib/auth.dart'),
          ('class', 'lib/components/auth.dart'),
          ('class', 'lib/src/services/auth.dart'),
          ('class', 'lib/src/auth.txt'),
          ('service', 'lib/src/auth.dart'),
          ('service', 'lib/src/services/nested/auth.dart'),
          ('service', 'lib/src/services/auth.txt'),
        ]) {
          final directory = _declarationPackage();
          final file = File('${directory.path}/${entry.$2}')
            ..createSync(recursive: true)
            ..writeAsStringSync('const original = 1;\n');
          final result = await Executor('tool', 'Tool.', '1.0.0', [
            ScaffoldClassCommand(directory),
            ScaffoldServiceCommand(directory),
          ]).fake().execute([entry.$1, 'token', entry.$2, '--append']);
          expect(result, isA<MambaFailureResult>(), reason: entry.toString());
          expect(file.readAsStringSync(), 'const original = 1;\n');
        }
      },
    );

    test('generated agent instructions explain the new scaffold workflows', () {
      final directory = tempDirectory();
      realScaffolding(directory).scaffold(
        'demo',
        'Demo.',
        installDependencies: false,
        initializeGitRepository: false,
      );
      final instructions = File('${directory.path}/demo/AGENTS.md')
          .readAsStringSync();

      expect(
        instructions,
        allOf([
          contains('mamba class <name>'),
          contains('mamba service <name>'),
          contains('--kind'),
          contains('--directory'),
          contains('lib/src/services/'),
          contains('skipped'),
          contains('Dart 3.13'),
          isNot(contains('Do not hand-write `lib/` or `test/` Dart files')),
        ]),
      );
      expect(
        File('${directory.path}/demo/CLAUDE.md').readAsStringSync(),
        '@AGENTS.md\n',
      );
    });

    test(
      'CLI command registry exposes both new scaffolds and their options',
      () async {
        final executor = Executor(
          'tool',
          'Tool.',
          '1.0.0',
          mambaScaffoldCommands(_declarationPackage()),
        ).fake();
        final help = await executor.execute(['--help']);
        expect(
          (help as MambaSuccessResult).output,
          allOf(contains('class'), contains('service')),
        );
        final classHelp = await executor.execute(['class', '--help']);
        expect(
          (classHelp as MambaSuccessResult).output,
          allOf(
            contains('--kind'),
            contains('--directory'),
            contains('--append'),
            contains('--test'),
          ),
        );
        final serviceHelp = await executor.execute(['service', '--help']);
        expect(
          (serviceHelp as MambaSuccessResult).output,
          allOf(
            contains('--append'),
            contains('--test'),
            isNot(contains('--directory')),
            isNot(contains('--kind')),
          ),
        );
      },
    );

    test(
      'append rejects an old test-file language override before writing',
      () async {
        final directory = _declarationPackage();
        final source = File('${directory.path}/lib/src/auth.dart')
          ..createSync(recursive: true)
          ..writeAsStringSync('const original = 1;\n');
        const suiteContents = '// @dart=3.12\nvoid main() {}\n';
        final suite = File('${directory.path}/test/src/auth_test.dart')
          ..createSync(recursive: true)
          ..writeAsStringSync(suiteContents);
        final result =
            await Executor('tool', 'Tool.', '1.0.0', [
              ScaffoldClassCommand(directory),
            ]).fake().execute([
              'class',
              'token',
              'lib/src/auth.dart',
              '--append',
              '--test',
            ]);

        expect(result, isA<MambaFailureResult>());
        expect(source.readAsStringSync(), 'const original = 1;\n');
        expect(suite.readAsStringSync(), suiteContents);
      },
    );

    test(
      'formatting failure happens before either output is written',
      () async {
        final directory = _declarationPackage();
        final result = await Executor('tool', 'Tool.', '1.0.0', [
          ScaffoldClassCommand(
            directory,
            formatSource: (source) {
              if (source.contains('void main()')) {
                throw FormatException('formatter unavailable');
              }
              return source;
            },
          ),
        ]).fake().execute(['class', 'token', '--test']);

        expect(result, isA<MambaFailureResult>());
        expect(
          File('${directory.path}/lib/src/token.dart').existsSync(),
          isFalse,
        );
        expect(
          File('${directory.path}/test/src/token_test.dart').existsSync(),
          isFalse,
        );
      },
    );

    test('test generation cannot escape through a symbolic link', () async {
      final directory = _declarationPackage();
      final outside = tempDirectory();
      if (!_directoryLink('${directory.path}/test', outside.path)) return;
      final result = await Executor('tool', 'Tool.', '1.0.0', [
        ScaffoldClassCommand(directory),
      ]).fake().execute(['class', 'token', '--test']);

      expect(result, isA<MambaFailureResult>());
      expect(outside.listSync(recursive: true), isEmpty);
      expect(
        File('${directory.path}/lib/src/token.dart').existsSync(),
        isFalse,
      );
    });

    test('append respects a source language-version override', () async {
      final directory = _declarationPackage();
      const original = '// @dart=3.12\nconst original = 1;\n';
      final source = File('${directory.path}/lib/src/auth.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync(original);
      final result = await Executor('tool', 'Tool.', '1.0.0', [
        ScaffoldClassCommand(directory),
      ]).fake().execute(['class', 'token', 'lib/src/auth.dart', '--append']);

      expect(result, isA<MambaFailureResult>());
      expect(source.readAsStringSync(), original);
    });

    test(
      'write failure removes new source and preserves existing outputs',
      () async {
        final directory = _declarationPackage();
        final blocker = File('${directory.path}/test/src')
          ..createSync(recursive: true)
          ..writeAsStringSync('not a directory');
        final result = await Executor('tool', 'Tool.', '1.0.0', [
          ScaffoldClassCommand(directory),
        ]).fake().execute(['class', 'token', '--test']);

        expect(result, isA<MambaFailureResult>());
        expect(
          File('${directory.path}/lib/src/token.dart').existsSync(),
          isFalse,
        );
        expect(blocker.readAsStringSync(), 'not a directory');
      },
    );

    test(
      'unsupported appended test suite leaves both original files unchanged',
      () async {
        final directory = _declarationPackage();
        final source = File('${directory.path}/lib/src/auth.dart')
          ..createSync(recursive: true)
          ..writeAsStringSync('const original = 1;\n');
        final suite = File('${directory.path}/test/src/auth_test.dart')
          ..createSync(recursive: true)
          ..writeAsStringSync('void main() => print("custom suite");\n');
        final result =
            await Executor('tool', 'Tool.', '1.0.0', [
              ScaffoldClassCommand(directory),
            ]).fake().execute([
              'class',
              'token',
              'lib/src/auth.dart',
              '--append',
              '--test',
            ]);

        expect(result, isA<MambaFailureResult>());
        expect(source.readAsStringSync(), 'const original = 1;\n');
        expect(
          suite.readAsStringSync(),
          'void main() => print("custom suite");\n',
        );
      },
    );

    test(
      'test generation mirrors source and visibly skips unfinished behavior',
      () async {
        final directory = _declarationPackage();
        final executor = Executor('tool', 'Tool.', '1.0.0', [
          ScaffoldClassCommand(directory),
          ScaffoldServiceCommand(directory),
        ]).fake();
        expect(
          await executor.execute([
            'class',
            'token',
            '--kind',
            'sealed',
            '--test',
          ]),
          isA<MambaSuccessResult>(),
        );
        expect(
          await executor.execute(['service', 'auth', '--test']),
          isA<MambaSuccessResult>(),
        );
        expect(
          File('${directory.path}/test/src/token_test.dart').readAsStringSync(),
          allOf(
            contains("import 'package:demo/src/token.dart';"),
            contains('group(Token,'),
            contains('skip:'),
            isNot(contains('Token()')),
            isNot(contains('Executor')),
          ),
        );
        expect(
          File('${directory.path}/test/src/services/auth_service_test.dart')
              .readAsStringSync(),
          allOf(contains('group(AuthService,'), contains('skip:')),
        );
      },
    );

    test(
      'both declarations append into their eligible existing libraries',
      () async {
        final directory = _declarationPackage();
        final classFile = File('${directory.path}/lib/src/auth.dart')
          ..createSync(recursive: true)
          ..writeAsStringSync('const existing = 1;\n');
        final serviceFile =
            File('${directory.path}/lib/src/services/security.dart')
              ..createSync(recursive: true)
              ..writeAsStringSync('const existing = 2;\n');
        final executor = Executor('tool', 'Tool.', '1.0.0', [
          ScaffoldClassCommand(directory),
          ScaffoldServiceCommand(directory),
        ]).fake();

        expect(
          await executor.execute([
            'class',
            'token',
            'lib/src/auth.dart',
            '--append',
          ]),
          isA<MambaSuccessResult>(),
        );
        expect(
          await executor.execute([
            'service',
            'auth',
            'lib/src/services/security.dart',
            '--append',
          ]),
          isA<MambaSuccessResult>(),
        );
        expect(
          classFile.readAsStringSync(),
          contains('final class const Token();'),
        );
        expect(
          serviceFile.readAsStringSync(),
          contains('interface class const AuthService();'),
        );
        expect(classFile.readAsStringSync(), contains('const existing = 1;'));
      },
    );

    test(
      'class rejects reserved and escaping directory destinations',
      () async {
        for (final target in [
          'lib',
          'lib/components',
          'lib/components/nested',
          'lib/src/services',
          'lib/src/services/nested',
          'lib/src/../../test',
          'lib/src/auth/../services',
        ]) {
          final directory = _declarationPackage();
          final result = await Executor('tool', 'Tool.', '1.0.0', [
            ScaffoldClassCommand(directory),
          ]).fake().execute(['class', 'token', '--directory', target]);

          expect(result, isA<MambaFailureResult>(), reason: target);
          expect(
            directory.listSync(recursive: true).whereType<File>().length,
            1,
          );
        }
      },
    );

    test('class creates a selected eligible directory', () async {
      final directory = _declarationPackage();
      final result =
          await Executor('tool', 'Tool.', '1.0.0', [
            ScaffoldClassCommand(directory),
          ]).fake().execute([
            'class',
            'token',
            '--directory',
            'lib/models/security',
          ]);

      expect(result, isA<MambaSuccessResult>());
      expect(
        File('${directory.path}/lib/models/security/token.dart')
            .readAsStringSync(),
        'final class const Token();\n',
      );
    });

    test('requires current package metadata and Dart 3.13 language', () async {
      for (final pubspec in <String?>[
        null,
        'name: [broken',
        'name: Bad-Name\nenvironment:\n  sdk: ^3.13.2\n',
        'name: demo\n',
        'name: demo\nenvironment:\n  sdk: ^3.12.0\n',
        'name: demo\nenvironment:\n  sdk: any\n',
        'name: demo\nenvironment:\n  sdk: not-a-version\n',
      ]) {
        final directory = tempDirectory();
        if (pubspec != null) {
          File('${directory.path}/pubspec.yaml').writeAsStringSync(pubspec);
        }
        final result = await Executor('tool', 'Tool.', '1.0.0', [
          ScaffoldClassCommand(directory),
        ]).fake().execute(['class', 'token']);

        expect(result, isA<MambaFailureResult>(), reason: pubspec);
        expect(Directory('${directory.path}/lib').existsSync(), isFalse);
      }
    });

    test('services normalize their suffix and own a fixed directory', () async {
      for (final name in ['auth', 'auth_service', 'auth_service_service']) {
        final directory = _declarationPackage();
        final result = await Executor('tool', 'Tool.', '1.0.0', [
          ScaffoldServiceCommand(directory),
        ]).fake().execute(['service', name]);

        expect(result, isA<MambaSuccessResult>());
        expect(
          File('${directory.path}/lib/src/services/auth_service.dart')
              .readAsStringSync(),
          'interface class const AuthService();\n',
        );
      }
    });

    test('class kind selects each supported declaration', () async {
      const kinds = {
        'plain': 'class',
        'final': 'final class',
        'interface': 'interface class',
        'abstract': 'abstract class',
        'abstract-interface': 'abstract interface class',
        'base': 'base class',
        'sealed': 'sealed class',
      };
      for (final entry in kinds.entries) {
        final directory = _declarationPackage();
        final result = await Executor('tool', 'Tool.', '1.0.0', [
          ScaffoldClassCommand(directory),
        ]).fake().execute(['class', 'token', '--kind', entry.key]);

        expect(result, isA<MambaSuccessResult>(), reason: entry.key);
        expect(
          File('${directory.path}/lib/src/token.dart').readAsStringSync(),
          '${entry.value} const Token();\n',
        );
      }
    });

    test('class creates a minimal final class under lib/src', () async {
      final directory = _declarationPackage();
      final result = await Executor('tool', 'Tool.', '1.0.0', [
        ScaffoldClassCommand(directory),
      ]).fake().execute(['class', 'auth_token']);

      expect(result, isA<MambaSuccessResult>());
      expect(
        File('${directory.path}/lib/src/auth_token.dart').readAsStringSync(),
        'final class const AuthToken();\n',
      );
    });
  });

  group('syntax-aware existing scaffolds', () {
    test(
      'test append rejects malformed unsupported or part suites unchanged',
      () async {
        for (final original in [
          'void main() {\n',
          'void main() => print(1);\n',
          'void helper() {}\n',
          'void main() {}\nvoid main() {}\n',
          'Iterable<int> main() sync* { yield 1; }\n',
          "part 'other.dart';\nvoid main() {}\n",
          "part of 'parent.dart';\nvoid main() {}\n",
        ]) {
          final directory = tempDirectory();
          File('${directory.path}/pubspec.yaml')
              .writeAsStringSync('name: demo\n');
          final source = File('${directory.path}/lib/admin.dart')
            ..createSync(recursive: true)
            ..writeAsStringSync('class AdminCommand {}\n');
          final suite = File('${directory.path}/test/admin_test.dart')
            ..createSync(recursive: true)
            ..writeAsStringSync(original);
          final result =
              await Executor('tool', 'Tool.', '1.0.0', [
                ScaffoldCommand(directory, sourceFormatter: sourceFormatter),
              ]).fake().execute([
                'command',
                'user',
                source.path,
                '--append',
                '--test',
              ]);

          expect(result, isA<MambaFailureResult>(), reason: original);
          expect(suite.readAsStringSync(), original);
          expect(source.readAsStringSync(), 'class AdminCommand {}\n');
        }
      },
    );
    test('command append rejects malformed syntax and language overrides unchanged', () async {
      for (final original in [
        'class AdminCommand {',
        "const text = 'unterminated;\n",
        '// @dart=2.19\nclass AdminCommand {}\n',
      ]) {
        final directory = tempDirectory();
        final source = File('${directory.path}/lib/admin.dart')
          ..createSync(recursive: true)
          ..writeAsStringSync(original);
        final result = await Executor('tool', 'Tool.', '1.0.0', [
          ScaffoldCommand(directory, sourceFormatter: sourceFormatter),
        ]).fake().execute(['command', 'user', source.path, '--append']);

        expect(result, isA<MambaFailureResult>(), reason: original);
        expect(source.readAsStringSync(), original);
      }
    });
    test(
      'test append rejects incompatible required imports unchanged',
      () async {
        for (final directive in [
          "import 'package:test/test.dart' as tests;",
          "import 'package:test/test.dart' show test;",
          "import 'package:mamba/executor.dart' hide Executor;",
          "import 'package:demo/admin.dart' as commands;",
          "import 'package:test/test.dart' if (dart.library.io) 'other.dart';",
        ]) {
          final directory = tempDirectory();
          File('${directory.path}/pubspec.yaml')
              .writeAsStringSync('name: demo\n');
          final source = File('${directory.path}/lib/admin.dart')
            ..createSync(recursive: true)
            ..writeAsStringSync('class UserCommand {}\n');
          final original = '$directive\nvoid main() {}\n';
          final suite = File('${directory.path}/test/admin_test.dart')
            ..createSync(recursive: true)
            ..writeAsStringSync(original);
          final result = await Executor('tool', 'Tool.', '1.0.0', [
            ScaffoldTestCommand(directory, sourceFormatter: sourceFormatter),
          ]).fake().execute(['test', 'user', source.path, '--append']);

          expect(result, isA<MambaFailureResult>(), reason: directive);
          expect(suite.readAsStringSync(), original);
          expect(source.readAsStringSync(), 'class UserCommand {}\n');
        }
      },
    );
    test(
      'test append inserts inside main before a trailing helper function',
      () async {
        final directory = tempDirectory();
        File('${directory.path}/pubspec.yaml')
            .writeAsStringSync('name: demo\n');
        final file = File('${directory.path}/lib/admin.dart')
          ..createSync(recursive: true)
          ..writeAsStringSync('class UserCommand {}\n');
        final suite = File('${directory.path}/test/admin_test.dart')
          ..createSync(recursive: true)
          ..writeAsStringSync(
            "import 'package:test/test.dart';\n\n"
            "void main() {\n  group('existing', () {});\n}\n\n"
            "void helper() { print('leave me alone'); }\n",
          );
        final result = await Executor('tool', 'Tool.', '1.0.0', [
          ScaffoldTestCommand(directory, sourceFormatter: sourceFormatter),
        ]).fake().execute(['test', 'user', file.path, '--append']);

        expect(result, isA<MambaSuccessResult>());
        final output = suite.readAsStringSync();
        expect(output, contains("group('existing', () {});"));
        expect(
          output,
          contains(
            "\n  });\n}\n\nvoid helper() { print('leave me alone'); }\n",
          ),
        );
        expect(output, contains("import 'package:demo/admin.dart';"));
        expect(output, contains("import 'package:mamba/executor.dart';"));
        expect(
          "import 'package:test/test.dart';".allMatches(output),
          hasLength(1),
        );
      },
    );
    test(
      'command append rejects all conflicting top-level declaration kinds',
      () async {
        for (final source in [
          'class UserCommand {}\n',
          'enum UserCommand { value }\n',
          'mixin UserCommand {}\n',
          'typedef UserCommand = void Function();\n',
          'typedef void UserCommand();\n',
          'void UserCommand() {}\n',
          'int get UserCommand => 1;\n',
          'set UserCommand(int value) {}\n',
          'extension UserCommand on int {}\n',
          'extension type UserCommand(int value) {}\n',
          'final other = 1, UserCommand = 2;\n',
        ]) {
          final directory = tempDirectory();
          final file = File('${directory.path}/lib/admin.dart')
            ..createSync(recursive: true)
            ..writeAsStringSync(source);
          final result = await Executor('tool', 'Tool.', '1.0.0', [
            ScaffoldCommand(directory, sourceFormatter: sourceFormatter),
          ]).fake().execute(['command', 'user', file.path, '--append']);

          expect(result, isA<MambaFailureResult>(), reason: source);
          expect(file.readAsStringSync(), source);
        }
      },
    );
    test(
      'command append rejects part layouts without changing source',
      () async {
        for (final source in [
          "part 'child.dart';\n",
          "part of 'parent.dart';\n",
        ]) {
          final directory = tempDirectory();
          final file = File('${directory.path}/lib/admin.dart')
            ..createSync(recursive: true)
            ..writeAsStringSync(source);
          final result = await Executor('tool', 'Tool.', '1.0.0', [
            ScaffoldCommand(directory, sourceFormatter: sourceFormatter),
          ]).fake().execute(['command', 'user', file.path, '--append']);

          expect(result, isA<MambaFailureResult>(), reason: source);
          expect(file.readAsStringSync(), source);
        }
      },
    );
    test(
      'test generation rejects malformed source without creating a suite',
      () async {
        final directory = tempDirectory();
        File('${directory.path}/pubspec.yaml')
            .writeAsStringSync('name: demo\n');
        final file = File('${directory.path}/lib/user.dart')
          ..createSync(recursive: true)
          ..writeAsStringSync('class UserCommand {');
        final result = await Executor('tool', 'Tool.', '1.0.0', [
          ScaffoldTestCommand(directory, sourceFormatter: sourceFormatter),
        ]).fake().execute(['test', 'user']);

        expect(result, isA<MambaFailureResult>());
        expect(Directory('${directory.path}/test').existsSync(), isFalse);
        expect(file.readAsStringSync(), 'class UserCommand {');
      },
    );
    test(
      'command append rejects a conflicting top-level name unchanged',
      () async {
        final directory = tempDirectory();
        final file = File('${directory.path}/lib/admin.dart')
          ..createSync(recursive: true)
          ..writeAsStringSync('const UserCommand = 1;\n');
        final result = await Executor('tool', 'Tool.', '1.0.0', [
          ScaffoldCommand(directory, sourceFormatter: sourceFormatter),
        ]).fake().execute(['command', 'user', file.path, '--append']);

        expect(result, isA<MambaFailureResult>());
        expect(file.readAsStringSync(), 'const UserCommand = 1;\n');
      },
    );
  });

  test('project command scaffolds the requested application', () async {
    final directory = tempDirectory();
    final projectScaffolder = FakeProjectScaffolder();
    final installPrompt = FakeInstallPrompt(shouldInstall: true);
    final gitPrompt = FakeGitPrompt(shouldInitialize: false);
    final result =
        await Executor('tool', 'Tool.', '1.0.0', [
          CreateProjectCommand(
            directory,
            cliMakerPrompt: FakeCliMakerPrompt(),
            projectScaffolder: projectScaffolder,
            installPrompt: installPrompt,
            gitPrompt: gitPrompt,
          ),
        ]).fake().execute([
          'create',
          'demo',
          '--description',
          'A demonstration CLI.',
        ]);

    expect(result.exitCode, 0);
    expect(installPrompt.questions, 1);
    expect(gitPrompt.questions, 1);
    expect(projectScaffolder.projects, [
      (
        packageName: 'demo',
        shortDescription: 'A demonstration CLI.',
        installDependencies: true,
        initializeGitRepository: false,
      ),
    ]);
    expect(
      (result as MambaSuccessResult).output,
      'Created Mamba command-line application in '
      '${directory.path}${Platform.pathSeparator}demo.',
    );
  });

  test('project scaffolder installs dependencies, Mamba skills, and Git', () {
    final directory = tempDirectory();
    final processRunner = FakeProjectProcessRunner();
    final projectScaffolder = realScaffolding(
      directory,
      processRunner: processRunner,
    );

    projectScaffolder.scaffold(
      'demo',
      "Manage Bob's \$tasks.",
      installDependencies: true,
      initializeGitRepository: true,
    );

    final projectDirectory = Directory(
      '${directory.path}${Platform.pathSeparator}demo',
    );
    expect(
      File('${projectDirectory.path}/pubspec.yaml').readAsStringSync(),
      allOf(
        contains('name: demo'),
        contains(r"description: 'Manage Bob''s $tasks.'"),
        contains('sdk: ^3.13.2'),
        contains('dev_dependencies:\n  lints: any\n  test: any'),
      ),
    );
    expect(
      File('${projectDirectory.path}/bin/demo.dart').readAsStringSync(),
      allOf(
        contains("import 'package:mamba/mamba.dart';\n\n"),
        contains("  'demo',\n"),
        contains(r"  'Manage Bob\'s \$tasks.',"),
        contains("  '0.0.0',\n"),
        contains(').create().execute(args);'),
      ),
    );
    expect(
      processRunner.invocations
          .map(
            (invocation) =>
                (invocation.$1, invocation.$2.join(' '), invocation.$3),
          )
          .toList(),
      [
        ('dart', 'pub get', projectDirectory.path),
        (
          'dart',
          'run skills@ get -p mamba --skill mamba-framework --agent generic',
          projectDirectory.path,
        ),
        (
          'dart',
          'run skills@ get -p mamba --skill mamba-framework --agent claude',
          projectDirectory.path,
        ),
        ('git', 'init', projectDirectory.path),
      ],
    );
  });

  test('project scaffolder points Claude Code at the agent instructions', () {
    final directory = tempDirectory();
    final projectScaffolder = realScaffolding(directory);

    projectScaffolder.scaffold(
      'demo',
      'A demonstration CLI.',
      installDependencies: true,
      initializeGitRepository: false,
    );

    final projectDirectory = Directory(
      '${directory.path}${Platform.pathSeparator}demo',
    );
    expect(
      File('${projectDirectory.path}/AGENTS.md').readAsStringSync(),
      allOf(
        contains('# AGENTS.md'),
        contains('## The mamba CLI'),
        contains('## What not to do'),
        contains(r'mamba command <name> --append <file>'),
        contains('throw `MambaException`'),
      ),
    );
    expect(
      File('${projectDirectory.path}/CLAUDE.md').readAsStringSync(),
      '@AGENTS.md\n',
    );
    expect(
      sourceFormatter.formatted,
      contains(allOf(endsWith('demo.dart'), isNot(contains('.md')))),
      reason: 'the generated executable is formatted, the documents are not',
    );
  });

  test('project scaffolder writes a Dart gitignore', () {
    final directory = tempDirectory();
    final projectScaffolder = realScaffolding(directory);

    projectScaffolder.scaffold(
      'demo',
      'A demonstration CLI.',
      installDependencies: true,
      initializeGitRepository: false,
    );

    final gitignore = File(
      '${directory.path}${Platform.pathSeparator}demo${Platform.pathSeparator}.gitignore',
    ).readAsStringSync();
    expect(
      gitignore,
      allOf(
        contains('https://www.toptal.com/developers/gitignore/api/dart'),
        contains('.dart_tool/'),
        contains('doc/api/'),
        contains('.env*'),
        contains('*.dart.js'),
        contains('.flutter-plugins'),
        isNot(matches(RegExp(r'^pubspec\.lock$', multiLine: true))),
      ),
      reason:
          'a scaffolded CLI commits its lockfile, so the template entry '
          'is dropped',
    );
  });

  test('project scaffolder claims a new child directory', () {
    final directory = tempDirectory();
    final processRunner = FakeProjectProcessRunner();
    final projectScaffolder = realScaffolding(
      directory,
      processRunner: processRunner,
    );

    projectScaffolder.scaffold(
      'demo',
      'A demonstration CLI.',
      installDependencies: true,
      initializeGitRepository: false,
    );

    final projectRoot = '${directory.path}/demo';
    expect(
      File('$projectRoot/pubspec.yaml').readAsStringSync(),
      contains('name: demo'),
    );
    expect(File('$projectRoot/bin/demo.dart').existsSync(), isTrue);
    expect(File('$projectRoot/AGENTS.md').existsSync(), isTrue);
  });

  test('project command rejects a dot as a package name', () async {
    final directory = tempDirectory();
    final workspace = Directory('${directory.path}/workspace')..createSync();
    final projectScaffolder = FakeProjectScaffolder();
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      CreateProjectCommand(
        workspace,
        cliMakerPrompt: FakeCliMakerPrompt(),
        projectScaffolder: projectScaffolder,
        installPrompt: FakeInstallPrompt(shouldInstall: true),
        gitPrompt: FakeGitPrompt(shouldInitialize: true),
      ),
    ]).fake().execute(['create', '.', '--description', 'A demonstration CLI.']);

    expect(result, isA<MambaFailureResult>());
    expect(projectScaffolder.projects, isEmpty);
    expect(workspace.listSync(), isEmpty);
  });

  test('project command rejects a package name that is not a name', () async {
    final directory = tempDirectory();
    final result =
        await Executor('tool', 'Tool.', '1.0.0', [
          CreateProjectCommand(
            directory,
            cliMakerPrompt: FakeCliMakerPrompt(),
            projectScaffolder: FakeProjectScaffolder(),
            installPrompt: FakeInstallPrompt(shouldInstall: true),
            gitPrompt: FakeGitPrompt(shouldInitialize: true),
          ),
        ]).fake().execute([
          'create',
          'My Project',
          '--description',
          'A demonstration CLI.',
        ]);

    expect(result, isA<MambaFailureResult>());
  });

  test('project scaffolder installs agent skills without dependencies', () {
    final directory = tempDirectory();
    final processRunner = FakeProjectProcessRunner();
    final projectScaffolder = realScaffolding(
      directory,
      processRunner: processRunner,
    );

    projectScaffolder.scaffold(
      'demo',
      'A demonstration CLI.',
      installDependencies: false,
      initializeGitRepository: false,
    );

    expect(
      processRunner.invocations
          .map((invocation) => invocation.$2.join(' '))
          .toList(),
      [
        'run skills@ get -p mamba --skill mamba-framework --agent generic',
        'run skills@ get -p mamba --skill mamba-framework --agent claude',
      ],
    );
  });

  test('project scaffolder skips Git when the user declines', () {
    final directory = tempDirectory();
    final processRunner = FakeProjectProcessRunner();
    final projectScaffolder = realScaffolding(
      directory,
      processRunner: processRunner,
    );

    projectScaffolder.scaffold(
      'demo',
      'A demonstration CLI.',
      installDependencies: true,
      initializeGitRepository: false,
    );

    final projectDirectory = Directory(
      '${directory.path}${Platform.pathSeparator}demo',
    );
    expect(
      processRunner.invocations
          .map(
            (invocation) =>
                (invocation.$1, invocation.$2.join(' '), invocation.$3),
          )
          .toList(),
      [
        ('dart', 'pub get', projectDirectory.path),
        (
          'dart',
          'run skills@ get -p mamba --skill mamba-framework --agent generic',
          projectDirectory.path,
        ),
        (
          'dart',
          'run skills@ get -p mamba --skill mamba-framework --agent claude',
          projectDirectory.path,
        ),
      ],
    );
  });

  test('project scaffolder quotes a YAML-unsafe package description', () {
    final directory = tempDirectory();
    final projectScaffolder = realScaffolding(directory);

    projectScaffolder.scaffold(
      'demo',
      "Manage: Bob's #1 tasks",
      installDependencies: true,
      initializeGitRepository: false,
    );

    final projectDirectory = Directory(
      '${directory.path}${Platform.pathSeparator}demo',
    );
    expect(
      File('${projectDirectory.path}/pubspec.yaml').readAsStringSync(),
      contains(r"description: 'Manage: Bob''s #1 tasks'"),
    );
    expect(
      File('${projectDirectory.path}/bin/demo.dart').readAsStringSync(),
      contains(r"'Manage: Bob\'s #1 tasks'"),
    );
  });

  test('project command answers both setup steps from flags alone', () async {
    final directory = tempDirectory();
    final projectScaffolder = FakeProjectScaffolder();
    final installPrompt = FakeInstallPrompt(shouldInstall: false);
    final gitPrompt = FakeGitPrompt(shouldInitialize: false);
    final result =
        await Executor('tool', 'Tool.', '1.0.0', [
          CreateProjectCommand(
            directory,
            cliMakerPrompt: FakeCliMakerPrompt(),
            projectScaffolder: projectScaffolder,
            installPrompt: installPrompt,
            gitPrompt: gitPrompt,
          ),
        ]).fake().execute([
          'create',
          'demo',
          '--description',
          'A demonstration CLI.',
          '--install',
          '--git',
        ]);

    expect(result.exitCode, 0);
    expect(installPrompt.questions, 0, reason: 'the flag answered the install');
    expect(gitPrompt.questions, 0, reason: 'the flag answered Git');
    expect(projectScaffolder.projects.single.installDependencies, isTrue);
    expect(projectScaffolder.projects.single.initializeGitRepository, isTrue);
    expect(
      (result as MambaSuccessResult).output,
      isNot(contains('dart pub get')),
    );
  });

  test('project command reports what finishes a declined install', () async {
    final directory = tempDirectory();
    final projectScaffolder = FakeProjectScaffolder();
    final result =
        await Executor('tool', 'Tool.', '1.0.0', [
          CreateProjectCommand(
            directory,
            cliMakerPrompt: FakeCliMakerPrompt(),
            projectScaffolder: projectScaffolder,
            installPrompt: FakeInstallPrompt(shouldInstall: false),
            gitPrompt: FakeGitPrompt(shouldInitialize: true),
          ),
        ]).fake().execute([
          'create',
          'demo',
          '--description',
          'A demonstration CLI.',
        ]);

    final projectPath = '${directory.path}${Platform.pathSeparator}demo';
    expect((result as MambaSuccessResult).output, '''
Created Mamba command-line application in $projectPath.
Run `dart pub get` in $projectPath to install its dependencies.''');
  });

  test('project command rejects an existing directory', () async {
    final directory = tempDirectory();
    Directory('${directory.path}/demo').createSync();
    final result =
        await Executor('tool', 'Tool.', '1.0.0', [
          CreateProjectCommand(
            directory,
            cliMakerPrompt: FakeCliMakerPrompt(),
            installPrompt: FakeInstallPrompt(shouldInstall: true),
            gitPrompt: FakeGitPrompt(shouldInitialize: false),
          ),
        ]).fake().execute([
          'create',
          'demo',
          '--description',
          'A demonstration CLI.',
        ]);

    expect(result.exitCode, 1);
    expect(
      (result as MambaFailureResult).message,
      'Cannot create demo: the directory already exists.',
    );
  });

  test('project command defaults the description without asking', () async {
    final directory = tempDirectory();
    final projectScaffolder = FakeProjectScaffolder();
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      CreateProjectCommand(
        directory,
        cliMakerPrompt: FakeCliMakerPrompt(),
        projectScaffolder: projectScaffolder,
        installPrompt: FakeInstallPrompt(shouldInstall: true),
        gitPrompt: FakeGitPrompt(shouldInitialize: false),
      ),
    ]).fake().execute(['create', 'demo']);

    expect(result.exitCode, 0);
    expect(
      projectScaffolder.projects.single.shortDescription,
      'This is a CLI app',
    );
  });

  test('project command accepts an equals-form description option', () async {
    final directory = tempDirectory();
    final projectScaffolder = FakeProjectScaffolder();
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      CreateProjectCommand(
        directory,
        cliMakerPrompt: FakeCliMakerPrompt(),
        projectScaffolder: projectScaffolder,
        installPrompt: FakeInstallPrompt(shouldInstall: true),
        gitPrompt: FakeGitPrompt(shouldInitialize: false),
      ),
    ]).fake().execute(['create', 'demo', '--description=A demonstration CLI.']);

    expect(result.exitCode, 0);
    expect(
      projectScaffolder.projects.single.shortDescription,
      'A demonstration CLI.',
    );
  });

  test('project command rejects a positional description', () async {
    final projectScaffolder = FakeProjectScaffolder();
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      CreateProjectCommand(
        tempDirectory(),
        cliMakerPrompt: FakeCliMakerPrompt(),
        projectScaffolder: projectScaffolder,
      ),
    ]).fake().execute(['create', 'demo', 'Old positional description']);

    expect(result.exitCode, 1);
    expect(projectScaffolder.projects, isEmpty);
  });

  test('project command requires a value after --description', () async {
    final projectScaffolder = FakeProjectScaffolder();
    final result = await Executor(
      'tool',
      'Tool.',
      '1.0.0',
      [
        CreateProjectCommand(
          tempDirectory(),
          cliMakerPrompt: FakeCliMakerPrompt(),
          projectScaffolder: projectScaffolder,
        ),
      ],
    ).fake().execute(['create', 'demo', '--install', '--git', '--description']);

    expect(result.exitCode, 1);
    expect((result as MambaFailureResult).message, contains('description'));
    expect(projectScaffolder.projects, isEmpty);
  });

  test('binary command scaffolds a process-facing executor', () async {
    final directory = tempDirectory();
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      ScaffoldBinaryCommand(directory, sourceFormatter: sourceFormatter),
    ]).fake().execute(['binary', 'demo']);

    expect(result.exitCode, 0);
    expect(
      File('${directory.path}/bin/demo.dart').readAsStringSync(),
      allOf(
        contains("  'demo',\n"),
        contains("  '0.0.0',\n"),
        contains(').create().execute(args);'),
      ),
    );
  });

  test('binary command rejects an existing executable', () async {
    final directory = tempDirectory();
    final file = File('${directory.path}/bin/demo.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync('existing');
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      ScaffoldBinaryCommand(directory, sourceFormatter: sourceFormatter),
    ]).fake().execute(['binary', 'demo']);

    expect(result, isA<MambaFailureResult>());
    expect((result as MambaFailureResult).message, contains('already exists'));
    expect(file.readAsStringSync(), 'existing');
  });

  test('test command scaffolds a grouped command suite', () async {
    final directory = tempDirectory();
    File('${directory.path}/pubspec.yaml').writeAsStringSync('name: demo\n');
    File('${directory.path}/lib/greet.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync('final class GreetCommand {}\n');
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      ScaffoldTestCommand(directory, sourceFormatter: sourceFormatter),
    ]).fake().execute(['test', 'greet']);

    expect(result.exitCode, 0);
    expect(
      File('${directory.path}/test/greet_test.dart').readAsStringSync(),
      allOf(
        contains("import 'package:demo/greet.dart';"),
        contains("group('GreetCommand'"),
        contains("test('shows help'"),
        contains('.fake()'),
        contains("execute(['greet', '--help'])"),
      ),
    );
  });

  test('test command rejects an existing suite', () async {
    final directory = tempDirectory();
    File('${directory.path}/pubspec.yaml').writeAsStringSync('name: demo\n');
    File('${directory.path}/lib/greet.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync('final class GreetCommand {}\n');
    final testFile = File('${directory.path}/test/greet_test.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync('existing');
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      ScaffoldTestCommand(directory, sourceFormatter: sourceFormatter),
    ]).fake().execute(['test', 'greet']);

    expect(result, isA<MambaFailureResult>());
    expect((result as MambaFailureResult).message, contains('already exists'));
    expect(testFile.readAsStringSync(), 'existing');
  });

  test(
    'test command appends a suite for a command in an existing file',
    () async {
      final directory = tempDirectory();
      File('${directory.path}/pubspec.yaml').writeAsStringSync('name: demo\n');
      final sourceFile = File('${directory.path}/lib/admin.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          'final class AdminCommand {}\nfinal class UserCommand {}\n',
        );
      final executor = Executor('tool', 'Tool.', '1.0.0', [
        ScaffoldTestCommand(directory, sourceFormatter: sourceFormatter),
      ]).fake();
      await executor.execute(['test', 'admin']);

      final result = await executor.execute([
        'test',
        'user',
        sourceFile.path,
        '--append',
      ]);

      expect(
        result.exitCode,
        0,
        reason: result is MambaFailureResult ? result.message : null,
      );
      final testSource = File('${directory.path}/test/admin_test.dart')
          .readAsStringSync();
      expect(testSource, contains("group('AdminCommand'"));
      expect(testSource, contains("group('UserCommand'"));
      expect('void main() {'.allMatches(testSource), hasLength(1));
    },
  );

  test('test command validates append arguments', () async {
    final directory = tempDirectory();
    final sourcePath = '${directory.path}/lib/admin.dart';
    final executor = Executor('tool', 'Tool.', '1.0.0', [
      ScaffoldTestCommand(directory, sourceFormatter: sourceFormatter),
    ]).fake();
    final cases = [
      (
        arguments: ['test', 'user', '--append'],
        message: '--append requires a file argument.',
      ),
      (
        arguments: ['test', 'user', sourcePath],
        message: 'The file argument requires --append.',
      ),
    ];

    for (final testCase in cases) {
      final result = await executor.execute(testCase.arguments);

      expect(result, isA<MambaFailureResult>());
      expect((result as MambaFailureResult).message, testCase.message);
    }
  });

  test('scaffolding command uses typed positional handle', () async {
    final directory = tempDirectory();
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      ScaffoldCommand(directory, sourceFormatter: sourceFormatter),
    ]).fake().execute(['command', 'demo']);
    expect(result.exitCode, 0);
    expect(
      File('${directory.path}/lib/demo.dart').readAsStringSync(),
      allOf(contains('extends Command'), contains("'Completed demo.'")),
    );
  });

  test('scaffolding command creates its test suite with --test', () async {
    final directory = tempDirectory();
    File('${directory.path}/pubspec.yaml').writeAsStringSync('name: demo\n');
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      ScaffoldCommand(directory, sourceFormatter: sourceFormatter),
    ]).fake().execute(['command', 'greet', '--test']);

    expect(result.exitCode, 0);
    expect(File('${directory.path}/lib/greet.dart').existsSync(), isTrue);
    expect(
      File('${directory.path}/test/greet_test.dart').readAsStringSync(),
      allOf(
        contains("import 'package:demo/greet.dart';"),
        contains("group('GreetCommand'"),
        contains('A floor, not coverage'),
        contains("test('rejects an input it does not declare'"),
        contains('isA<MambaFailureResult>()'),
      ),
    );
  });

  test(
    'the generated suite type-checks and passes against its own package',
    () async {
      final directory = tempDirectory();
      // A usable pubspec, because the generated suite is run as a real Dart
      // test and the runner reads the environment constraint of the package it
      // finds there.
      File('${directory.path}/pubspec.yaml').writeAsStringSync(
        'name: demo\n'
        'environment:\n'
        '  sdk: ^3.13.0\n'
        'dependencies:\n'
        '  mamba: any\n'
        'dev_dependencies:\n'
        '  test: any\n',
      );
      // The generated project declares `mamba: any`, which would resolve to
      // the published package and test the suite against code that is not this
      // one. An override points it here instead, and `--offline` keeps the
      // check hermetic because everything it needs is already in the cache.
      File('${directory.path}/pubspec_overrides.yaml').writeAsStringSync(
        'dependency_overrides:\n'
        '  mamba:\n'
        '    path: ${_packageRoot().path}\n',
      );
      final result = await Executor('tool', 'Tool.', '1.0.0', [
        ScaffoldCommand(directory, sourceFormatter: sourceFormatter),
      ]).fake().execute(['command', 'greet', '--test']);

      expect(result.exitCode, 0);
      final install = Process.runSync('dart', [
        'pub',
        'get',
        '--offline',
      ], workingDirectory: directory.path);
      expect(
        install.exitCode,
        0,
        reason:
            'could not resolve the generated package:\n'
            '${install.stdout}${install.stderr}',
      );

      final analysis = Process.runSync('dart', [
        'analyze',
        '${directory.path}/test/greet_test.dart',
      ]);
      expect(
        analysis.exitCode,
        0,
        reason: 'generated suite does not analyze:\n${analysis.stdout}',
      );

      final run = Process.runSync('dart', [
        'test',
        '--reporter',
        'expanded',
        'test/greet_test.dart',
      ], workingDirectory: directory.path);
      expect(
        run.exitCode,
        0,
        reason: 'generated suite does not pass:\n${run.stdout}${run.stderr}',
      );
      // Both generated tests must appear by name: a suite that silently ran
      // nothing would still report that it passed.
      for (final name in [
        'shows help',
        'rejects an input it does not declare',
      ]) {
        expect(
          run.stdout,
          contains(name),
          reason: 'generated suite did not run "$name":\n${run.stdout}',
        );
      }
    },
  );

  test(
    'scaffolding command leaves no command when its test cannot be created',
    () async {
      final directory = tempDirectory();
      File('${directory.path}/pubspec.yaml').writeAsStringSync('name: demo\n');
      final testFile = File('${directory.path}/test/greet_test.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync('existing');
      final result = await Executor('tool', 'Tool.', '1.0.0', [
        ScaffoldCommand(directory, sourceFormatter: sourceFormatter),
      ]).fake().execute(['command', 'greet', '--test']);

      expect(result, isA<MambaFailureResult>());
      expect(File('${directory.path}/lib/greet.dart').existsSync(), isFalse);
      expect(testFile.readAsStringSync(), 'existing');
    },
  );

  test('scaffolding command creates a group command when requested', () async {
    final directory = tempDirectory();
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      ScaffoldCommand(directory, sourceFormatter: sourceFormatter),
    ]).fake().execute(['command', 'demo', '--group']);

    expect(result.exitCode, 0);
    expect(
      File('${directory.path}/lib/demo.dart').readAsStringSync(),
      allOf(contains('extends GroupCommand'), contains(': super([]);')),
    );
  });

  test(
    'scaffolding component creates a prompt that awaits Clix line input',
    () async {
      final directory = tempDirectory();
      final result = await Executor('tool', 'Tool.', '1.0.0', [
        ScaffoldComponentCommand(directory, sourceFormatter: sourceFormatter),
      ]).fake().execute(['component', 'prompt', 'ask']);

      expect(result.exitCode, 0);
      expect(
        File('${directory.path}/lib/components/ask.dart').readAsStringSync(),
        allOf(
          contains('final class AskComponent'),
          contains('Future<String?> render() async'),
          contains('ClixInput(prompt: label).interact()'),
        ),
      );
    },
  );

  test(
    'scaffolding component reads its selector choices from a field',
    () async {
      final directory = tempDirectory();
      await Executor('tool', 'Tool.', '1.0.0', [
        ScaffoldComponentCommand(directory, sourceFormatter: sourceFormatter),
      ]).fake().execute(['component', 'selector', 'choose']);

      expect(
        File('${directory.path}/lib/components/choose.dart').readAsStringSync(),
        allOf(
          contains('required this.options'),
          contains('Future<String?> render() async'),
          contains('ClixSelector('),
        ),
      );
    },
  );

  test(
    'scaffolding component browses the filesystem through a render',
    () async {
      final directory = tempDirectory();
      final result = await Executor('tool', 'Tool.', '1.0.0', [
        ScaffoldComponentCommand(directory, sourceFormatter: sourceFormatter),
      ]).fake().execute(['component', 'picker', 'target']);

      expect(result.exitCode, 0);
      expect(
        File('${directory.path}/lib/components/target.dart').readAsStringSync(),
        allOf(
          contains('Future<String?> render() async'),
          contains('ClixDirectoryPicker(prompt: label).interact()'),
        ),
      );
    },
  );

  test(
    'scaffolding component awaits the work an indicator reports on',
    () async {
      final directory = tempDirectory();
      final result = await Executor('tool', 'Tool.', '1.0.0', [
        ScaffoldComponentCommand(directory, sourceFormatter: sourceFormatter),
      ]).fake().execute(['component', 'indicator', 'report']);

      expect(result.exitCode, 0);
      expect(
        File('${directory.path}/lib/components/report.dart').readAsStringSync(),
        allOf(
          contains('Future<T> render<T>(Future<T> Function() work)'),
          contains('Spinner(label, type: type)'),
          contains('spinner().whileRunning(work)'),
        ),
      );
    },
  );

  test('scaffolding component offers every kind as a subcommand', () async {
    final directory = tempDirectory();
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      ScaffoldComponentCommand(directory, sourceFormatter: sourceFormatter),
    ]).fake().execute(['component', '--help']);

    expect(
      stripAnsi((result as MambaSuccessResult).output!),
      allOf(
        contains('prompt'),
        contains('selector'),
        contains('picker'),
        contains('indicator'),
      ),
    );
  });

  test(
    'scaffolding component leaves no command when the file exists',
    () async {
      final directory = tempDirectory();
      final componentDirectory = Directory('${directory.path}/lib/components')
        ..createSync(recursive: true);
      File('${componentDirectory.path}/ask.dart').writeAsStringSync('mine');
      final result = await Executor('tool', 'Tool.', '1.0.0', [
        ScaffoldComponentCommand(directory, sourceFormatter: sourceFormatter),
      ]).fake().execute(['component', 'prompt', 'ask']);

      expect(result, isA<MambaFailureResult>());
      expect(
        File('${componentDirectory.path}/ask.dart').readAsStringSync(),
        'mine',
      );
    },
  );

  test('scaffolding group command creates a compatible test suite', () async {
    final directory = tempDirectory();
    File('${directory.path}/pubspec.yaml').writeAsStringSync('name: demo\n');
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      ScaffoldCommand(directory, sourceFormatter: sourceFormatter),
    ]).fake().execute(['command', 'admin', '--group', '--test']);

    expect(result.exitCode, 0);
    expect(
      File('${directory.path}/lib/admin.dart').readAsStringSync(),
      contains('extends GroupCommand'),
    );
    expect(
      File('${directory.path}/test/admin_test.dart').readAsStringSync(),
      allOf(
        contains("group('AdminCommand'"),
        contains("execute(['admin', '--help'])"),
      ),
    );
  });

  test('scaffolding command rejects an existing file', () async {
    final directory = tempDirectory();
    final file = File('${directory.path}/lib/demo.dart')
      ..createSync(recursive: true);
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      ScaffoldCommand(directory, sourceFormatter: sourceFormatter),
    ]).fake().execute(['command', 'demo']);

    expect(result.exitCode, 1);
    expect(
      (result as MambaFailureResult).message,
      'Cannot create demo: the file already exists.',
    );
    expect(file.existsSync(), isTrue);
  });

  test('scaffolding command appends a command to an existing file', () async {
    final directory = tempDirectory();
    final file = File('${directory.path}/lib/admin.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync(
        "import 'package:mamba/mamba.dart';\n\n"
        'final class AdminCommand extends GroupCommand {\n'
        '  new() : super([]);\n'
        "  String get name => 'admin';\n"
        "  String get shortDescription => 'Manage users.';\n"
        '}\n',
      );

    final result = await Executor('tool', 'Tool.', '1.0.0', [
      ScaffoldCommand(directory, sourceFormatter: sourceFormatter),
    ]).fake().execute(['command', 'user', file.path, '--append']);

    expect(result.exitCode, 0);
    expect(
      file.readAsStringSync(),
      allOf(
        contains('class AdminCommand extends GroupCommand'),
        contains('class UserCommand extends Command'),
        contains("'Completed user.'"),
      ),
    );
  });

  test('scaffolding command appends a command and its test suite', () async {
    final directory = tempDirectory();
    File('${directory.path}/pubspec.yaml').writeAsStringSync('name: demo\n');
    final file = File('${directory.path}/lib/admin.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync(
        "import 'package:mamba/mamba.dart';\n\n"
        'final class AdminCommand extends GroupCommand {\n'
        '  new() : super([]);\n'
        "  String get name => 'admin';\n"
        "  String get shortDescription => 'Manage users.';\n"
        '}\n',
      );

    final result =
        await Executor('tool', 'Tool.', '1.0.0', [
          ScaffoldCommand(directory, sourceFormatter: sourceFormatter),
        ]).fake().execute([
          'command',
          'user',
          file.path,
          '--append',
          '--group',
          '--test',
        ]);

    expect(result.exitCode, 0);
    expect(
      file.readAsStringSync(),
      contains('class UserCommand extends GroupCommand'),
    );
    expect(
      File('${directory.path}/test/admin_test.dart').readAsStringSync(),
      allOf(
        contains("import 'package:demo/admin.dart';"),
        contains("group('UserCommand'"),
      ),
    );
  });

  test('scaffolding command validates append arguments', () async {
    final directory = tempDirectory();
    final missingFile = '${directory.path}/lib/admin.dart';
    final executor = Executor('tool', 'Tool.', '1.0.0', [
      ScaffoldCommand(directory, sourceFormatter: sourceFormatter),
    ]).fake();
    final cases = [
      (
        arguments: ['command', 'user', '--append'],
        message: '--append requires a file argument.',
      ),
      (
        arguments: ['command', 'user', missingFile],
        message: 'The file argument requires --append.',
      ),
      (
        arguments: ['command', 'user', missingFile, '--append'],
        message: 'Cannot append user: $missingFile does not exist.',
      ),
    ];

    for (final testCase in cases) {
      final result = await executor.execute(testCase.arguments);

      expect(result, isA<MambaFailureResult>());
      expect((result as MambaFailureResult).message, testCase.message);
    }
  });

  test('generated test suite orders imports around the package name', () async {
    final directory = tempDirectory();
    final projectScaffolder = realScaffolding(directory);

    // A name sorting after both Mamba and test proves the order follows the
    // package name instead of a fixed sequence.
    projectScaffolder.scaffold(
      'zzztool',
      'A demonstration CLI.',
      installDependencies: false,
      initializeGitRepository: false,
    );

    final projectDirectory = Directory('${directory.path}/zzztool');
    await Executor('tool', 'Tool.', '1.0.0', [
      ScaffoldCommand(projectDirectory, sourceFormatter: sourceFormatter),
    ]).fake().execute(['command', 'greet', '--test']);

    expect(
      File('${projectDirectory.path}/test/greet_test.dart').readAsStringSync(),
      startsWith(
        "import 'package:mamba/executor.dart';\n"
        "import 'package:test/test.dart';\n"
        "import 'package:zzztool/greet.dart';\n",
      ),
    );
  });

  test(
    'project scaffolder writes analysis options and the lints dependency',
    () {
      final directory = tempDirectory();
      final projectScaffolder = realScaffolding(directory);

      projectScaffolder.scaffold(
        'demo',
        'A demonstration CLI.',
        installDependencies: false,
        initializeGitRepository: false,
      );

      expect(
        File('${directory.path}/demo/analysis_options.yaml').readAsStringSync(),
        allOf(
          contains('include: package:lints/recommended.yaml'),
          contains('strict-inference: true'),
          contains('- no_dynamic_casts'),
          contains('- no_raw_types'),
          contains('- strict_top_level_inference'),
        ),
      );
      expect(
        File('${directory.path}/demo/pubspec.yaml').readAsStringSync(),
        contains('dev_dependencies:\n  lints: any\n  test: any\n'),
      );
    },
  );

  test('generated sources are already dart-format clean', () async {
    final directory = tempDirectory();
    final projectScaffolder = DirectoryProjectScaffolder(
      directory,
      processRunner: FakeProjectProcessRunner(),
      sourceFormatter: SystemSourceFormatter(),
    );

    projectScaffolder.scaffold(
      'demo',
      'A demonstration CLI.',
      installDependencies: false,
      initializeGitRepository: false,
    );

    final projectDirectory = Directory('${directory.path}/demo');
    await Executor('tool', 'Tool.', '1.0.0', [
      ScaffoldCommand(
        projectDirectory,
        sourceFormatter: SystemSourceFormatter(),
      ),
      ScaffoldBinaryCommand(
        projectDirectory,
        sourceFormatter: SystemSourceFormatter(),
      ),
    ]).fake().execute(['command', 'greet', '--test']);
    await Executor('tool', 'Tool.', '1.0.0', [
      ScaffoldBinaryCommand(
        projectDirectory,
        sourceFormatter: SystemSourceFormatter(),
      ),
    ]).fake().execute(['binary', 'helper']);

    expect(_unformattedPaths(projectDirectory), isEmpty);
  });

  test(
    'generated sources stay format clean at the edges of the line limit',
    () async {
      final directory = tempDirectory();
      final projectScaffolder = DirectoryProjectScaffolder(
        directory,
        processRunner: FakeProjectProcessRunner(),
        sourceFormatter: SystemSourceFormatter(),
      );

      projectScaffolder.scaffold(
        'deploy_production_toolkit',
        'A deliberately long description that pushes every generated line past '
            'the eighty column limit the formatter wraps at.',
        installDependencies: false,
        initializeGitRepository: false,
      );

      final projectDirectory = Directory(
        '${directory.path}/deploy_production_toolkit',
      );
      await Executor('tool', 'Tool.', '1.0.0', [
        ScaffoldCommand(
          projectDirectory,
          sourceFormatter: SystemSourceFormatter(),
        ),
      ]).fake().execute([
        'command',
        'synchronise_deployments_across_regions',
        '--group',
        '--test',
      ]);

      expect(_unformattedPaths(projectDirectory), isEmpty);
    },
  );
}

bool _directoryLink(String path, String target) {
  try {
    Link(path).createSync(target);
    return true;
  } on FileSystemException catch (error) {
    // Directory junctions exercise the same containment boundary on Windows
    // without requiring the symbolic-link privilege.
    if (Platform.isWindows) {
      final result = Process.runSync('cmd', [
        '/c',
        'mklink',
        '/J',
        path.replaceAll('/', r'\'),
        target.replaceAll('/', r'\'),
      ]);
      if (result.exitCode == 0) return true;
    }
    markTestSkipped('Directory links unavailable: $error');
    return false;
  }
}

Directory _declarationPackage() {
  final directory = tempDirectory();
  File('${directory.path}/pubspec.yaml')
      .writeAsStringSync('name: demo\nenvironment:\n  sdk: ^3.13.2\n');
  return directory;
}

/// The generated Dart files `dart format` would rewrite, which is every one of
/// them when a template's layout does not already match the formatter.
///
/// The formatter's exit status is checked first: a `dart format` that fails for
/// any other reason prints no `Changed` lines, and reading that silence as
/// "everything is formatted" is a false green.
List<String> _unformattedPaths(Directory projectDirectory) {
  final result = Process.runSync('dart', [
    'format',
    '--output=none',
    '--set-exit-if-changed',
    'bin',
    'lib',
    'test',
  ], workingDirectory: projectDirectory.path);

  expect(
    result.exitCode,
    anyOf(0, 1),
    reason: 'dart format failed: ${result.stderr}',
  );

  return RegExp(r'Changed (\S+)')
      .allMatches(result.stdout.toString())
      .map((match) => match.group(1)!.replaceAll(r'\', '/'))
      .toList();
}

/// The checkout these tests run in, found by walking up from the working
/// directory dart test runs in.
Directory _packageRoot() {
  var root = Directory.current.absolute;
  while (!File('${root.path}/pubspec.yaml').existsSync()) {
    final parent = root.parent;
    if (parent.path == root.path) {
      throw StateError('No pubspec above ${Directory.current.path}');
    }
    root = parent;
  }
  return root;
}
