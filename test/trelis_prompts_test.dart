import 'dart:async';
import 'dart:io';

import 'package:mamba/executor.dart' show MambaFailureResult;
import 'package:mamba/mamba.dart';
import 'package:mamba/mamba_cli.dart';
import 'package:test/test.dart';

import 'fixtures.dart';
import 'fixtures/trelis_io.dart';

void main() {
  test('create asks only for installation and Git', () async {
    final io = scriptedTrelisTheme(['n\n', 'y\n']);
    final scaffolder = FakeProjectScaffolder();
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      CreateProjectCommand(
        Directory.current,
        projectScaffolder: scaffolder,
        terminalTheme: io.theme,
      ),
    ]).fake().execute(['create', 'probe']);

    expect(result.exitCode, 0);
    expect(scaffolder.projects, [
      (
        packageName: 'probe',
        shortDescription: 'This is a CLI app',
        installDependencies: false,
        initializeGitRepository: true,
      ),
    ]);
    expect(io.output.toString(), isNot(contains('Short description')));
    expect(io.output.toString(), contains('Install dependencies?'));
    expect(io.output.toString(), contains('Initialize a Git repository?'));
  });

  test('Trelis setup prompts preserve bare-Enter defaults', () async {
    final io = scriptedTrelisTheme(['\n', '\n']);
    final scaffolder = FakeProjectScaffolder();
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      CreateProjectCommand(
        Directory.current,
        projectScaffolder: scaffolder,
        terminalTheme: io.theme,
      ),
    ]).fake().execute(['create', 'probe']);

    expect(result.exitCode, 0);
    expect(scaffolder.projects.single.installDependencies, isTrue);
    expect(scaffolder.projects.single.initializeGitRepository, isFalse);
  });

  test('injected setup prompts remain the application seam', () async {
    final installPrompt = FakeInstallPrompt(shouldInstall: false);
    final gitPrompt = FakeGitPrompt(shouldInitialize: true);
    final scaffolder = FakeProjectScaffolder();
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      CreateProjectCommand(
        Directory.current,
        projectScaffolder: scaffolder,
        installPrompt: installPrompt,
        gitPrompt: gitPrompt,
      ),
    ]).fake().execute(['create', 'probe']);

    expect(result.exitCode, 0);
    expect(installPrompt.questions, 1);
    expect(gitPrompt.questions, 1);
    expect(scaffolder.projects.single.installDependencies, isFalse);
    expect(scaffolder.projects.single.initializeGitRepository, isTrue);
  });

  group('setup outcome failures', () {
    Future<String> failureMessage(StructuralTheme theme) async {
      final result = await Executor('tool', 'Tool.', '1.0.0', [
        CreateProjectCommand(
          Directory.current,
          projectScaffolder: FakeProjectScaffolder(),
          terminalTheme: theme,
        ),
      ]).fake().execute(['create', 'probe']);
      expect(result, isA<MambaFailureResult>());
      return (result as MambaFailureResult).message;
    }

    for (final (answers, expected) in [
      (['/cancel\r'], 'was cancelled'),
      (['\x03'], 'was interrupted'),
      (<String>[], 'No input available'),
    ]) {
      test('aborts when input produces $expected', () async {
        final message = await failureMessage(
          scriptedTrelisTheme(answers).theme,
        );
        expect(message, contains(expected));
      });
    }

    test('aborts when the prompt is unavailable', () async {
      final input = StreamController<String>();
      final blockingRendered = Completer<void>();
      final output = _TokenSink('Blocking?', blockingRendered);
      final theme = RailTheme(
        io: IoRecipe.scripted(
          input: input.stream,
          output: output,
          ownershipIdentity: Object(),
          supportsRich: false,
        ),
      );
      final blockingPrompt = theme.confirm('Blocking?').prompt();
      await blockingRendered.future.timeout(const Duration(seconds: 1));

      expect(await failureMessage(theme), contains('is unavailable'));

      input.add('\n');
      expect(await blockingPrompt, isA<Accepted<bool>>());
      await input.close();
    });
  });

  for (final (descriptionArgs, expectedDescription) in [
    (<String>[], 'This is a CLI app'),
    (['--description', 'Provided description'], 'Provided description'),
  ]) {
    test(
      'create with $descriptionArgs and setup flags reads no input',
      () async {
        final io = scriptedTrelisTheme([]);
        final scaffolder = FakeProjectScaffolder();
        final result =
            await Executor('tool', 'Tool.', '1.0.0', [
              CreateProjectCommand(
                Directory.current,
                projectScaffolder: scaffolder,
                terminalTheme: io.theme,
              ),
            ]).fake().execute([
              'create',
              'probe',
              ...descriptionArgs,
              '--install',
              '--git',
            ]);
        expect(result.exitCode, 0);
        expect(io.output.toString(), isNot(contains('Install dependencies?')));
        expect(scaffolder.projects, [
          (
            packageName: 'probe',
            shortDescription: expectedDescription,
            installDependencies: true,
            initializeGitRepository: true,
          ),
        ]);
      },
    );
  }
}

final class _TokenSink(final String token, final Completer<void> seen)
    implements StringSink {
  final StringBuffer _output = StringBuffer();

  void _record(Object? object) {
    _output.write(object);
    if (!seen.isCompleted && _output.toString().contains(token)) {
      seen.complete();
    }
  }

  @override
  void write(Object? object) => _record(object);

  @override
  void writeAll(Iterable<dynamic> objects, [String separator = '']) =>
      _record(objects.join(separator));

  @override
  void writeCharCode(int charCode) => _record(String.fromCharCode(charCode));

  @override
  void writeln([Object? object = '']) {
    _record(object);
    _record('\n');
  }
}
