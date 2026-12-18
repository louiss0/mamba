import 'dart:io';

import 'package:chalkdart/chalk.dart';
import 'package:mamba/command.dart';
import 'package:mamba/context.dart';
import 'package:mamba/errors.dart';
import 'package:mamba/executor.dart';

final class InputCommand extends Command with HookRunner {
  String? _input;

  @override
  String get name => 'input';

  @override
  String get shortDescription => 'Read standard input.';

  @override
  void preRun(
    ValueOf valueOf,
    MambaReadContext context,
    ProcessedStandardInput? input,
  ) {
    _input = input?.utf8Text;
  }

  @override
  String run(ValueOf valueOf, List<String> args) => _input ?? 'no input';

  @override
  void postRun(ValueOf valueOf, MambaReadContext context) {
    _input = null;
  }
}

final _stdinContext = MambaContextKey<String>();

final class StdinLifecycleCommand extends Command with HookRunner {
  @override
  String get name => 'probe';
  @override
  String get shortDescription => 'Report stdin lifecycle events.';
  @override
  void preRun(
    ValueOf valueOf,
    MambaReadContext context,
    ProcessedStandardInput? input,
  ) {
    stdout.writeln('pre:${input?.bytes.length}:${context.get(_stdinContext)}');
  }

  @override
  String? run(ValueOf valueOf, List<String> args) {
    stdout.writeln('run');
    return null;
  }

  @override
  void postRun(ValueOf valueOf, MambaReadContext context) =>
      stdout.writeln('post');
}

final class StdinLifecycleGroup extends GroupCommand with PersistentHookRunner {
  new() : super([StdinLifecycleCommand()]);
  @override
  String get name => 'stdin-group';
  @override
  String get shortDescription => 'Set up before collecting stdin.';
  @override
  Future<void> prePersistentRun(ValueOf valueOf, MambaContext context) async {
    context.set(_stdinContext, const MambaContextString('ready'));
    stdout.writeln('setup');
    await stdout.flush();
  }

  @override
  void postPersistentRun(ValueOf valueOf, MambaReadContext context) =>
      stdout.writeln('persistent-post');
}

final class FailureCommand extends Command {
  new() : super(aliases: const [Alias('legacy-fail', deprecated: true)]);
  @override
  String get name => 'fail';

  @override
  String get shortDescription => 'Fail execution.';

  @override
  String run(ValueOf valueOf, List<String> args) {
    throw MambaException('process failed', exitCode: 7);
  }
}

final class SilentCommand extends Command {
  @override
  String get name => 'silent';

  @override
  String get shortDescription => 'Produce no output.';

  @override
  String? run(ValueOf valueOf, List<String> args) => null;
}

final class EchoCommand extends Command {
  new() : super(aliases: const [Alias('legacy-echo', deprecated: true)]);
  @override
  String get name => 'echo';

  @override
  String get shortDescription => 'Return two lines without a trailing newline.';

  @override
  String run(ValueOf valueOf, List<String> args) => 'line one\nline two';
}

final class ErrorTextCommand extends Command {
  @override
  String get name => 'error-text';

  @override
  String get shortDescription => 'Fail with error text.';

  @override
  String run(ValueOf valueOf, List<String> args) {
    throw MambaException('error text', exitCode: 9);
  }
}

final class UnicodeCommand extends Command {
  @override
  String get name => 'unicode';

  @override
  String get shortDescription => 'Return non-ASCII text.';

  @override
  String run(ValueOf valueOf, List<String> args) => 'héllo — ünïcode ☃';
}

final class RunFailureCommand extends Command with HookRunner {
  @override
  String get name => 'run-fails';

  @override
  String get shortDescription => 'Skip the post-hook after a run failure.';

  @override
  void preRun(
    ValueOf valueOf,
    MambaReadContext context,
    ProcessedStandardInput? input,
  ) {}

  @override
  void postRun(ValueOf valueOf, MambaReadContext context) {
    throw MambaException('cleanup failed', exitCode: 5);
  }

  @override
  String run(ValueOf valueOf, List<String> args) {
    throw MambaException('run failed', exitCode: 7);
  }
}

final class PostFailureCommand extends Command with HookRunner {
  new() : super(aliases: const [Alias('legacy-post', deprecated: true)]);
  @override
  String get name => 'post-fails';

  @override
  String get shortDescription => 'Succeed in run and fail in the post-hook.';

  @override
  void preRun(
    ValueOf valueOf,
    MambaReadContext context,
    ProcessedStandardInput? input,
  ) {}

  @override
  String run(ValueOf valueOf, List<String> args) => 'output';

  @override
  void postRun(ValueOf valueOf, MambaReadContext context) {
    throw MambaException('command post failed', exitCode: 5);
  }
}

final class PostFailureGroup extends GroupCommand with PersistentHookRunner {
  new()
    : super(
        [PostFailureCommand()],
        aliases: const [Alias('legacy-group', deprecated: true)],
      );

  @override
  String get name => 'post-group';

  @override
  String get shortDescription => 'Fail in the persistent post-hook too.';

  @override
  void prePersistentRun(ValueOf valueOf, MambaContext context) {}

  @override
  void postPersistentRun(ValueOf valueOf, MambaReadContext context) {
    throw MambaException('group post failed', exitCode: 9);
  }
}

Future<void> main(List<String> args) {
  final initialExitCode = Platform.environment['MAMBA_TEST_INITIAL_EXIT_CODE'];
  if (initialExitCode != null) exitCode = int.parse(initialExitCode);
  final colorLevel = Platform.environment['MAMBA_TEST_COLOR_LEVEL'];
  if (colorLevel != null) chalk.level = int.parse(colorLevel);
  if (Platform.environment['MAMBA_TEST_STDIN_TYPE'] == 'true') {
    stderr.write('stdin-type:${stdioType(stdin).name}\n');
  }
  final configuredLimit = Platform.environment['MAMBA_TEST_STDIN_LIMIT'];
  return Executor(
    'process-cli',
    'Exercise process execution.',
    '1.0.0',
    [
      InputCommand(),
      StdinLifecycleGroup(),
      FailureCommand(),
      SilentCommand(),
      EchoCommand(),
      ErrorTextCommand(),
      UnicodeCommand(),
      RunFailureCommand(),
      PostFailureGroup(),
    ],
    standardInputLimitBytes: configuredLimit == 'unlimited'
        ? null
        : int.parse(configuredLimit ?? '33554432'),
  ).create().execute(args);
}
