import 'dart:convert';
import 'dart:io';

import 'package:mamba/executor.dart';
import 'package:mamba/mamba.dart';
import 'package:mamba/mamba_cli.dart';

void emitResult(Object? value) =>
    stdout.writeln('TRELIS_RESULT=${jsonEncode(value)}');

Object? promptOutcome<T>(PromptResult<T> result) => switch (result) {
  Accepted<T>(:final value) => value,
  Cancelled<T>() => 'cancelled',
  Interrupted<T>() => 'interrupted',
  InputEnded<T>() => 'input-ended',
  Unavailable<T>(:final reason) => 'unavailable: $reason',
};

final class RecordingScaffolder implements ProjectScaffolder {
  @override
  void scaffold(
    String packageName,
    String shortDescription, {
    required bool installDependencies,
    required bool initializeGitRepository,
  }) => emitResult({
    'description': shortDescription,
    'install': installDependencies,
    'git': initializeGitRepository,
  });
}

Future<void> main(List<String> arguments) async {
  switch (arguments.first) {
    case 'create' || 'create-custom' || 'create-flags':
      final result =
          await Executor('probe', 'Probe.', '1.0.0', [
            CreateProjectCommand(
              Directory.current,
              projectScaffolder: RecordingScaffolder(),
            ),
          ]).fake().execute([
            'create',
            'keyboard_probe',
            if (arguments.first == 'create-custom') ...[
              '--description',
              'Custom description',
            ],
            if (arguments.first == 'create-flags') ...['--install', '--git'],
          ]);
      if (result case MambaFailureResult(:final message)) {
        emitResult({'error': message});
        exitCode = result.exitCode;
      }
    case 'input':
      emitResult(
        promptOutcome(
          await mambaTerminalTheme().textInput('Trelis input').prompt(),
        ),
      );
    case 'inputs':
      emitResult([
        promptOutcome(
          await mambaTerminalTheme().textInput('First input').prompt(),
        ),
        promptOutcome(
          await mambaTerminalTheme().textInput('Second input').prompt(),
        ),
      ]);
    case 'spinner':
      final spinner = await mambaTerminalTheme()
          .spinner('Trelis spinner')
          .start();
      emitResult(await spinner.run(() async => 17));
    case 'spinner-error':
      try {
        final spinner = await mambaTerminalTheme()
            .spinner('Trelis spinner')
            .start();
        await spinner.run<int>(() async => throw StateError('work failed'));
      } on StateError catch (error) {
        emitResult(error.message);
      }
    default:
      throw ArgumentError.value(arguments, 'arguments');
  }
}
