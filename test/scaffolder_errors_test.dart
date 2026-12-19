import 'dart:io';

import 'package:mamba/executor.dart';
import 'package:mamba/mamba_cli.dart';
import 'package:test/test.dart';

/// The declaration errors the scaffolder refuses to work with.
///
/// Each one is a way a person can invoke it wrongly, so each is worth a message
/// they can act on rather than a file left half written.
void main() {
  late Directory directory;

  setUp(() => directory = Directory.systemTemp.createTempSync('mamba_cli_'));
  tearDown(() => directory.deleteSync(recursive: true));

  /// Writes [contents] at [path] under the temporary directory.
  File write(String path, [String contents = '']) =>
      File('${directory.path}/$path')
        ..createSync(recursive: true)
        ..writeAsStringSync(contents);

  /// The file at [path] under the temporary directory.
  File file(String path) => File('${directory.path}/$path');

  Future<MambaExecutionResult> test_(List<String> args) => Executor(
    'tool',
    'Tool.',
    '1.0.0',
    [ScaffoldTestCommand(directory)],
  ).fake().execute(['test', ...args]);

  Matcher failsWith(String fragment) => isA<MambaFailureResult>().having(
    (failure) => failure.error.exception.message,
    'message',
    contains(fragment),
  );

  group('test command', () {
    test('refuses a command file that does not exist', () async {
      write('pubspec.yaml', 'name: demo\n');

      expect(await test_(['greet']), failsWith('does not exist'));
    });

    test('refuses a pubspec with no usable package name', () async {
      write('pubspec.yaml', 'title: demo\n');
      write('lib/greet.dart');

      expect(await test_(['greet']), failsWith('no valid package name'));
    });

    test('refuses a suite file that already exists', () async {
      write('pubspec.yaml', 'name: demo\n');
      write('lib/greet.dart');
      write('test/greet_test.dart', 'existing');

      expect(await test_(['greet']), failsWith('already exists'));
      expect(file('test/greet_test.dart').readAsStringSync(), 'existing');
    });
  });

  group('defaults', () {
    test('creates a command and test suite with no injected seams', () async {
      write('pubspec.yaml', 'name: demo\n');

      final result = await Executor('tool', 'Tool.', '1.0.0', [
        ScaffoldCommand(directory),
      ]).fake().execute(['command', 'greet', '--test']);

      expect(result.exitCode, 0);
      expect(file('lib/greet.dart').existsSync(), isTrue);
      expect(file('test/greet_test.dart').existsSync(), isTrue);
    });

    test('uses the real prompts when none are supplied', () {
      // Constructing the command is enough: the defaults are built eagerly, and
      // nothing is asked because no invocation happens here.
      expect(() => CreateProjectCommand(directory), returnsNormally);
    });

    test('creates a binary and a test suite with the defaults', () async {
      write('pubspec.yaml', 'name: demo\n');
      write('lib/greet.dart', "import 'package:mamba/mamba.dart';\n");

      final binary = await Executor('tool', 'Tool.', '1.0.0', [
        ScaffoldBinaryCommand(directory),
      ]).fake().execute(['binary', 'demo']);
      final test = await Executor('tool', 'Tool.', '1.0.0', [
        ScaffoldTestCommand(directory),
      ]).fake().execute(['test', 'greet']);

      expect(
        binary,
        isA<MambaSuccessResult>(),
        reason: 'binary: ${binary.toString()}',
      );
      expect(
        test,
        isA<MambaSuccessResult>(),
        reason: 'test: ${test.toString()}',
      );
    });

    test('offers every kind as a subcommand without injected seams', () async {
      write('pubspec.yaml', 'name: demo\n');
      write('lib/greet.dart', "import 'package:mamba/mamba.dart';\n");

      final result = await Executor('tool', 'Tool.', '1.0.0', [
        ScaffoldComponentCommand(directory),
      ]).fake().execute(['component', 'prompt', 'ask']);

      expect(result, isA<MambaSuccessResult>());
    });
  });
}
