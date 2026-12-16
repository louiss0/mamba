import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:mamba/prepared_flags.dart';
import 'package:mamba/command.dart';
import 'package:mamba/context.dart';
import 'package:mamba/errors.dart';
import 'package:mamba/executor.dart';
import 'package:mamba/help_formatter.dart';
import 'package:mamba/registry.dart';
import 'package:test/test.dart';
import 'package:mocktail/mocktail.dart';

import 'fixtures.dart';

String stripAnsi(String value) =>
    value.replaceAll(RegExp(r'\x1B\[[0-9;]*m'), '');

final class _CustomCompletionCommand extends CompletionCommand {
  new({super.createFile});

  @override
  String get name => 'finish';

  @override
  String get shortDescription => 'Finish custom work.';

  @override
  String? run(ValueOf valueOf, List<String> args) =>
      'custom:${super.run(valueOf, args)}';
}

final class ResultCommand extends Command with HookRunner {
  new(
    this.events, {
    this.failPre = false,
    this.failRun = false,
    this.failPost = false,
    super.aliases,
  }) : super(flags: [enabled]);
  static final enabled = BooleanFlag('enabled');
  final List<String> events;
  final bool failPre;
  final bool failRun;
  final bool failPost;
  @override
  String get name => 'run';
  @override
  String get shortDescription => 'Runs.';
  @override
  void preRun(
    ValueOf valueOf,
    MambaReadContext context,
    ProcessedStandardInput? input,
  ) {
    events.add('pre');
    if (failPre) throw Exception('pre failed');
    expect(valueOf(enabled), isA<bool>());
  }

  @override
  String run(ValueOf valueOf, List<String> args) {
    events.add('run');
    if (failRun) throw MambaException('run failed', exitCode: 7);
    return 'output';
  }

  @override
  void postRun(ValueOf valueOf, MambaReadContext context) {
    events.add('post');
    if (failPost) throw MambaException('post failed', exitCode: 9);
  }
}

final class Persistent extends GroupCommand with PersistentHookRunner {
  new(
    this.events,
    super.commands, {
    this.failPre = false,
    this.failPost = false,
    super.aliases,
  }) : super();
  final List<String> events;
  final bool failPre;
  final bool failPost;
  @override
  String get name => 'group';
  @override
  String get shortDescription => 'Group.';
  @override
  void prePersistentRun(ValueOf valueOf, MambaContext context) {
    events.add('pre-group');
    if (failPre) throw MambaException('persistent pre failed', exitCode: 6);
  }

  @override
  void postPersistentRun(ValueOf valueOf, MambaReadContext context) {
    events.add('post-group');
    if (failPost) throw MambaException('persistent failed', exitCode: 8);
  }
}

final class NumericReadCommand extends Command {
  new()
    : super(
        mandatoryPositionals: [counts, ratio],
        discretionaryPositionals: [scale],
      );
  static const counts = RepeatedIntPositional('counts', max: 3);
  static const ratio = DoublePositional(
    'ratio',
    range: (min: -1, max: 1),
    step: 0.5,
  );
  static final scale = IntPositional.withDefault('scale', defaultValue: 2);
  @override
  String get name => 'numbers';
  @override
  String get shortDescription => 'Read numeric positionals.';
  @override
  String run(ValueOf valueOf, List<String> args) =>
      '${valueOf(counts)}:${valueOf(ratio)}:${valueOf(scale)}:$args';
}

final _contextValue = MambaContextKey<String>();

final class ContextReader extends Command with HookRunner {
  @override
  String get name => 'read';
  @override
  String get shortDescription => 'Reads hook context.';

  @override
  void preRun(
    ValueOf valueOf,
    MambaReadContext context,
    ProcessedStandardInput? input,
  ) {
    expect(context.get(_contextValue), 'available');
  }

  @override
  void postRun(ValueOf valueOf, MambaReadContext context) {
    expect(context.get(_contextValue), 'available');
  }

  @override
  String? run(ValueOf valueOf, List<String> args) => null;
}

final class ContextWriter extends GroupCommand with PersistentHookRunner {
  new(super.commands) : super();
  @override
  String get name => 'context';
  @override
  String get shortDescription => 'Writes hook context.';

  @override
  void prePersistentRun(ValueOf valueOf, MambaContext context) {
    context.set(_contextValue, const MambaContextString('available'));
  }

  @override
  void postPersistentRun(ValueOf valueOf, MambaReadContext context) {
    expect(context.get(_contextValue), 'available');
  }
}

final class RetainingContextWriter extends GroupCommand
    with PersistentHookRunner {
  new(super.commands) : super();
  @override
  String get name => 'retaining';
  @override
  String get shortDescription => 'Retains hook context.';

  @override
  void prePersistentRun(ValueOf valueOf, MambaContext context) {
    if (context.get(_contextValue) == null) {
      context.set(_contextValue, const MambaContextString('available'));
    }
  }
}

final class BareGroup extends GroupCommand {
  new(super.commands);

  @override
  String get name => 'git';

  @override
  String get shortDescription => 'Groups commands.';
}

/// A group whose name and default sub-command a test chooses.
final class _DefaultingNamedGroup extends GroupCommand {
  new(
    this.events,
    super.commands,
    this.groupName, {
    super.defaultSubCommandPath,
    super.aliases,
  });

  final List<String> events;
  final String groupName;

  @override
  String get name => groupName;

  @override
  String get shortDescription => 'Groups commands.';
}

/// Records that it ran, so a test can name the command that actually ran.
final class _LeafNamed extends Command {
  new(this.events, this.leafName, {super.aliases});

  final List<String> events;
  final String leafName;

  @override
  String get name => leafName;

  @override
  String get shortDescription => 'Records that it ran.';

  @override
  String run(ValueOf valueOf, List<String> args) {
    events.add(leafName);
    return leafName;
  }
}

/// Records the command path it was reached by, so a test can name the command
/// that actually ran.
final class PathRecordingCommand extends Command {
  new(this.path, this.commandName);

  final List<String> path;
  final String commandName;

  @override
  String get name => commandName;

  @override
  String get shortDescription => 'Records its command path.';

  @override
  String run(ValueOf valueOf, List<String> args) {
    path.add(name);
    return name;
  }
}

final class PathRecordingGroup extends GroupCommand {
  new(this.path, super.commands, this.groupName);

  final List<String> path;
  final String groupName;

  @override
  String get name => groupName;

  @override
  String get shortDescription => 'Groups commands.';
}

final class DefaultingGroup extends GroupCommand {
  new(super.commands, {required super.defaultSubCommandPath});

  @override
  String get name => 'git';

  @override
  String get shortDescription => 'Groups commands.';
}

final class DefaultPostHookCommand extends Command with HookRunner {
  @override
  String get name => 'default-post';

  @override
  String get shortDescription => 'Uses the default post-run hook.';

  @override
  void preRun(
    ValueOf valueOf,
    MambaReadContext context,
    ProcessedStandardInput? input,
  ) {}

  @override
  String run(ValueOf valueOf, List<String> args) => 'complete';
}

final class LabelCommand extends Command {
  new() : super(options: [label]);
  static final label = StringOption('label');
  @override
  String get name => 'label-command';
  @override
  String get shortDescription => 'Reads a label.';
  @override
  String? run(ValueOf valueOf, List<String> args) => valueOf(label);
}

/// Records the positional values it runs with, in invocation order.
final class _PositionalLeaf extends Command {
  new(this.file) : super(mandatoryPositionals: [file]);

  final MandatoryPositional<Object?> file;
  final List<String> seen = [];

  @override
  String get name => 'positional-leaf';

  @override
  String get shortDescription => 'Reads one positional.';

  @override
  String run(ValueOf valueOf, List<String> args) {
    seen.add(valueOf(file).toString());
    return 'positional-leaf';
  }
}

final class CountCommand extends Command with HookRunner {
  new(this.events) : super(options: [count]);
  static final count = IntOption.withDefault('count', defaultValue: 3);
  final List<String> events;
  @override
  String get name => 'count-command';
  @override
  String get shortDescription => 'Counts.';
  @override
  void preRun(
    ValueOf valueOf,
    MambaReadContext context,
    ProcessedStandardInput? input,
  ) {
    events.add('pre:${valueOf(count)}');
  }

  @override
  String run(ValueOf valueOf, List<String> args) {
    events.add('run:${valueOf(count)}');
    return 'counted';
  }

  @override
  void postRun(ValueOf valueOf, MambaReadContext context) {
    events.add('post');
  }
}

final class DefaultCommand extends Command {
  new(this.events);
  final List<String> events;
  @override
  String get name => 'default';

  @override
  String get shortDescription => 'Runs by default.';

  @override
  List<Alias> get aliases => const [Alias('d')];

  @override
  String run(ValueOf valueOf, List<String> args) {
    events.add('run');
    return 'default output';
  }
}

final class InvalidContextWriter extends GroupCommand
    with PersistentHookRunner {
  new() : super([ResultCommand(<String>[])]);
  @override
  String get name => 'invalid';
  @override
  String get shortDescription => 'Writes invalid hook context.';

  @override
  void prePersistentRun(ValueOf valueOf, MambaContext context) {
    final dynamic rawKey = _contextValue;
    // This test exists to prove a dynamic write is rejected, so the implicit
    // cast is the behaviour under test rather than an oversight.
    // ignore: no_dynamic_casts
    context.set(rawKey, const MambaContextBool(true));
  }
}

final class GlobalAccessorCommand extends Command {
  new(this.configuration);

  final AccessorListOption configuration;

  @override
  String get name => 'read-config';

  @override
  String get shortDescription => 'Reads global configuration.';

  @override
  String run(ValueOf valueOf, List<String> args) {
    final values = valueOf(configuration);
    return values['host'] as String;
  }
}

final class DryRunFlagReader extends Command {
  @override
  String get name => 'read-flags';

  @override
  String get shortDescription => 'Read prepared flags.';

  @override
  String run(ValueOf valueOf, List<String> args) =>
      '${valueOf(MambaPreparedFlags.dryRun)}';
}

final class _ControlledCommand extends Command {
  final entered = Completer<void>();
  final release = Completer<void>();
  bool first = true;
  @override
  String get name => 'wait';
  @override
  String get shortDescription => 'Controlled execution.';
  @override
  Future<String> run(ValueOf valueOf, List<String> args) async {
    if (first) {
      first = false;
      entered.complete();
      await release.future;
    }
    return 'done';
  }
}

final class _ValueProbe extends Command {
  new({
    this.action,
    super.flags,
    super.options,
    super.mandatoryPositionals,
    super.discretionaryPositionals,
    super.accessors,
  });
  final FutureOr<String?> Function(ValueOf, List<String>)? action;
  @override
  String get name => 'run';
  @override
  String get shortDescription => 'Observe public invocation values.';
  @override
  FutureOr<String?> run(ValueOf valueOf, List<String> args) =>
      action?.call(valueOf, args);
}

final class _InputScope extends GroupCommand with PersistentHookRunner {
  new(
    super.commands, {
    super.propagatedFlags,
    super.propagatedOptions,
    super.options,
    super.conflicts,
    this.observe,
    this.observeContext,
  });
  final void Function(ValueOf)? observe;
  final void Function(MambaContext)? observeContext;
  @override
  String get name => 'scope';
  @override
  String get shortDescription => 'Scoped inputs.';
  @override
  void prePersistentRun(ValueOf valueOf, MambaContext context) {
    observe?.call(valueOf);
    observeContext?.call(context);
  }
}

enum _Pick { one, two }

MambaExecutor<MambaExecutionResult> _probeExecutor(_ValueProbe command) =>
    Executor('app', 'Application.', '1.0.0', [command]).fake();

final class _PlainBrandedHelp extends HelpFormatter {
  final delegate = MambaHelpFormatter(
    presentation: HelpPresentation(color: false, width: 60),
  );
  @override
  String format(CommandRegistry registry) =>
      'Brand\n${delegate.format(registry)}';
  @override
  void formatLongDescription(StringBuffer buffer, String text) =>
      delegate.formatLongDescription(buffer, text);
}

final class _HelpStdout extends Mock implements Stdout;

Future<String> _productionHelp(
  Executor executor,
  HelpTerminalCapabilities Function() capabilities,
) async {
  final output = StringBuffer();
  final sink = _HelpStdout();
  when(() => sink.write(any())).thenAnswer((call) {
    output.write(call.positionalArguments.single);
  });
  await IOOverrides.runZoned(
    () => executor.create(helpCapabilities: capabilities).execute(['--help']),
    stdout: () => sink,
  );
  return output.toString();
}

void main() {
  test(
    'production help tolerates filesystem terminal dimension failure',
    () async {
      final sink = _HelpStdout();
      final output = StringBuffer();
      when(() => sink.hasTerminal).thenReturn(true);
      when(() => sink.terminalColumns)
          .thenThrow(FileSystemException('no dimensions'));
      when(() => sink.write(any()))
          .thenAnswer((call) => output.write(call.positionalArguments.single));

      await IOOverrides.runZoned(
        () => Executor(
          'tool',
          'A tool.',
          '1.0.0',
          [],
        ).create().execute(['--help']),
        stdout: () => sink,
      );

      expect(output.toString(), contains('-h|--help'));
    },
  );

  group('deprecated alias warnings', () {
    test(
      'reports each explicit nested alias without changing success',
      () async {
        final executor = Executor('tool', 'Tool.', '1.0.0', [
          TestGroupCommand(
            'remote',
            [
              TestCommand(
                'add',
                'Add.',
                aliases: const [Alias('old', deprecated: true)],
              ),
            ],
            'Remotes.',
            aliases: const [Alias('old', deprecated: true)],
          ),
        ]).fake();
        final result = await executor.execute(['old', 'old']);
        expect(
          result,
          isA<MambaSuccessResult>().having((r) => r.output, 'output', ''),
        );
        expect(result.exitCode, 0);
        expect(result.warnings.map((warning) => warning.alias), ['old', 'old']);
        expect(result.warnings.map((warning) => warning.tokenIndex), [0, 1]);
        expect(result.warnings.first.commandPath, ['tool', 'remote']);
        expect(result.warnings.last.commandPath, ['tool', 'remote', 'add']);
        expect(
          result.warnings.last.message,
          'Warning: command alias "old" is deprecated; use "tool remote add" instead.',
        );
        expect(() => result.warnings.clear(), throwsUnsupportedError);
        expect(
          () => result.warnings.last.commandPath.clear(),
          throwsUnsupportedError,
        );
      },
    );

    test(
      'canonical, nondeprecated, and default alias use stays quiet',
      () async {
        final events = <String>[];
        final executor = Executor(
          'tool',
          'Tool.',
          '1.0.0',
          [
            _DefaultingNamedGroup(
              events,
              [
                _LeafNamed(
                  events,
                  'run',
                  aliases: const [
                    Alias('old-run', deprecated: true),
                    Alias('r'),
                  ],
                ),
              ],
              'group',
              aliases: const [Alias('old-group', deprecated: true), Alias('g')],
              defaultSubCommandPath: ['old-run'],
            ),
          ],
          defaultCommandPath: ['old-group'],
        ).fake();
        for (final args in <List<String>>[
          [],
          ['group'],
          ['group', 'run'],
          ['g', 'r'],
        ]) {
          final result = await executor.execute(args);
          expect(
            result,
            isA<MambaSuccessResult>().having((r) => r.output, 'output', 'run'),
          );
          expect(result.warnings, isEmpty, reason: '$args');
        }
        final explicit = await executor.execute(['old-group']);
        expect(explicit.warnings.map((w) => w.alias), ['old-group']);
        expect(events, List.filled(5, 'run'));
      },
    );

    test(
      'alias-like values and trailing arguments are not command use',
      () async {
        final output = StringOption('output', short: 'o');
        final executor = Executor(
          'tool',
          'Tool.',
          '1.0.0',
          [
            TestCommand(
              'run',
              'Run.',
              aliases: const [Alias('old', deprecated: true)],
              discretionaryPositionals: [NormalPositional.optional('text')],
              variadic: NormalVariadic(),
            ),
          ],
          options: [output],
          defaultCommandPath: ['old'],
        ).fake();
        for (final args in <List<String>>[
          ['--output', 'old'],
          ['-o', 'old'],
          ['--output=old'],
          ['-o=old'],
          ['run', 'old'],
          ['run', '--', 'old'],
        ]) {
          final result = await executor.execute(args);
          expect(result, isA<MambaSuccessResult>(), reason: '$args');
          expect(result.warnings, isEmpty, reason: '$args');
        }
      },
    );

    test('help and version retain warnings but do not run hooks', () async {
      final events = <String>[];
      final executor = Executor('tool', 'Tool.', '1.0.0', [
        ResultCommand(events, aliases: const [Alias('old', deprecated: true)]),
      ]).fake();
      for (final control in ['--help', '--version']) {
        final canonical =
            await executor.execute(['run', control]) as MambaSuccessResult;
        final aliased =
            await executor.execute(['old', control]) as MambaSuccessResult;
        expect(aliased.output, canonical.output);
        expect(aliased.warnings.single.alias, 'old');
        expect(aliased.exitCode, 0);
        expect((await executor.execute([control, 'old'])).warnings, isEmpty);
      }
      expect(events, isEmpty);
    });

    test(
      'preserves every failure phase, status, error path, and retained output',
      () async {
        for (final phase in MambaExecutionPhase.values) {
          final events = <String>[];
          final executor = Executor('tool', 'Tool.', '1.0.0', [
            Persistent(
              events,
              [
                ResultCommand(
                  events,
                  aliases: const [Alias('old', deprecated: true)],
                  failPre: phase == MambaExecutionPhase.preRun,
                  failRun: phase == MambaExecutionPhase.run,
                  failPost: phase == MambaExecutionPhase.postRun,
                ),
              ],
              failPre: phase == MambaExecutionPhase.prePersistentRun,
              failPost: phase == MambaExecutionPhase.postPersistentRun,
            ),
          ]).fake();
          final tail = phase == MambaExecutionPhase.parse
              ? ['--typo']
              : <String>[];
          final canonical = await executor.execute([
            'group',
            'run',
            ...tail,
          ]) as MambaFailureResult;
          final aliased = await executor.execute([
            'group',
            'old',
            ...tail,
          ]) as MambaFailureResult;
          expect(aliased.error.phase, phase);
          expect(aliased.exitCode, canonical.exitCode);
          expect(aliased.message, canonical.message);
          expect(aliased.error.commandPath, canonical.error.commandPath);
          expect(aliased.error.stackTrace.toString(), isNotEmpty);
          expect(aliased.output, canonical.output);
          expect(aliased.warnings.single.alias, 'old');
          expect(aliased.warnings.single.commandPath, ['tool', 'group', 'run']);
        }
      },
    );

    test(
      'fake warning delivery never accesses process streams or exit status',
      () async {
        final before = exitCode;
        final result = await IOOverrides.runZoned(
          () => Executor('tool', 'Tool.', '1.0.0', [
            TestCommand(
              'run',
              'Run.',
              aliases: const [Alias('old', deprecated: true)],
            ),
          ]).fake().execute(['old']),
          stdin: () => throw StateError('fake read stdin'),
          stdout: () => throw StateError('fake wrote stdout'),
          stderr: () => throw StateError('fake wrote stderr'),
        );
        expect(result.warnings.single.alias, 'old');
        expect(exitCode, before);
      },
    );

    Future<ProcessResult> production(
      List<String> args, {
      int initialExitCode = 0,
    }) => Process.run(
      Platform.resolvedExecutable,
      ['run', 'test/fixtures/process_cli.dart', ...args],
      environment: {
        'MAMBA_TEST_COLOR_LEVEL': '0',
        'MAMBA_TEST_INITIAL_EXIT_CODE': '$initialExitCode',
      },
    );

    test('production sends warnings only to stderr without changing stdout or existing status', () async {
      final result = await production(['legacy-echo'], initialExitCode: 23);
      expect(result.exitCode, 23);
      expect(result.stdout, 'line one\nline two');
      expect(
        result.stderr,
        'Warning: command alias "legacy-echo" is deprecated; use "process-cli echo" instead.\n',
      );
    });

    test('production warnings preserve a command failure and retained post-hook output', () async {
      final failure = await production(['legacy-fail']);
      expect(failure.exitCode, 7);
      expect(failure.stdout, isEmpty);
      expect(
        failure.stderr,
        'Warning: command alias "legacy-fail" is deprecated; use "process-cli fail" instead.\nprocess failed',
      );
      final postFailure = await production(['legacy-group', 'legacy-post']);
      expect(postFailure.exitCode, 5);
      expect(postFailure.stdout, 'output');
      expect(
        postFailure.stderr,
        'Warning: command alias "legacy-group" is deprecated; use "process-cli post-group" instead.\n'
        'Warning: command alias "legacy-post" is deprecated; use "process-cli post-group post-fails" instead.\n'
        'command post failed',
      );
    });

    test('production preserves help and version short-circuits with stderr warnings', () async {
      for (final control in ['--help', '--version']) {
        final result = await production(['legacy-fail', control]);
        expect(result.exitCode, 0);
        expect(
          result.stdout,
          control == '--version'
              ? 'process-cli 1.0.0'
              : contains('process-cli fail'),
        );
        expect(
          result.stderr,
          'Warning: command alias "legacy-fail" is deprecated; use "process-cli fail" instead.\n',
        );
      }
    });

    test('caller-created results snapshot their warning collections', () {
      final path = ['tool', 'run'];
      final warning = MambaAliasWarning('old', path, 0);
      final warnings = [warning];
      final result = MambaSuccessResult('output', warnings: warnings);
      path.clear();
      warnings.clear();
      expect(result.warnings.single.commandPath, ['tool', 'run']);
      expect(() => result.warnings.add(warning), throwsUnsupportedError);
    });
  });
  group('help presentation boundary', () {
    test(
      'system detection falls back when terminal dimensions are unavailable',
      () async {
        final sink = _HelpStdout();
        final output = StringBuffer();
        when(() => sink.hasTerminal).thenReturn(true);
        when(() => sink.terminalColumns)
            .thenThrow(StdoutException('no dimensions'));
        when(
          () => sink.write(any()),
        ).thenAnswer((call) => output.write(call.positionalArguments.single));
        await IOOverrides.runZoned(
          () => Executor(
            'tool',
            'A tool.',
            '1.0.0',
            [],
            helpPresentation: HelpPresentation(color: false),
          ).create().execute(['--help']),
          stdout: () => sink,
        );
        expect(
          output.toString(),
          contains('[ -h|--help ] Show this help message.'),
        );
      },
    );

    test('capabilities are resolved for each production invocation', () async {
      final sink = _HelpStdout();
      final output = StringBuffer();
      when(() => sink.write(any()))
          .thenAnswer((call) => output.write(call.positionalArguments.single));
      var terminal = true;
      final adapter = Executor('tool', 'A tool.', '1.0.0', []).create(
        helpCapabilities: () =>
            HelpTerminalCapabilities(stdoutIsTerminal: terminal),
      );
      await IOOverrides.runZoned(() async {
        await adapter.execute(['--help']);
        expect(output.toString(), contains('\x1b['));
        output.clear();
        terminal = false;
        await adapter.execute(['--help']);
        expect(output.toString(), isNot(contains('\x1b')));
      }, stdout: () => sink);
    });
    test('production uses terminal color and falls back to width 80', () async {
      final executor = Executor(
        'tool',
        'A tool.',
        '1.0.0',
        [],
        longDescription:
            'one two three four five six seven eight nine ten '
            'eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen',
      );
      for (final columns in <int?>[null, 0, -1]) {
        final output = await _productionHelp(
          executor,
          () =>
              HelpTerminalCapabilities(stdoutIsTerminal: true, width: columns),
        );
        expect(output, contains('\x1b['));
        expect(
          stripAnsi(output),
          contains(
            'one two three four five six seven eight nine ten eleven twelve thirteen fourteen\nfifteen sixteen seventeen eighteen',
          ),
        );
      }
    });

    test('redirected production help is plain with fallback width', () async {
      final output = await _productionHelp(
        Executor('tool', 'A tool.', '1.0.0', []),
        () => HelpTerminalCapabilities(stdoutIsTerminal: false, width: 12),
      );
      expect(output, isNot(contains('\x1b')));
      expect(output, contains('[ -h|--help ] Show this help message.'));
    });

    test('explicit help settings bypass detection in both adapters', () async {
      final executor = Executor(
        'tool',
        'A tool.',
        '1.0.0',
        [],
        longDescription: 'Alpha beta gamma delta epsilon.',
        helpPresentation: HelpPresentation(color: true, width: 24),
      );
      final output = await _productionHelp(
        executor,
        () => throw StateError('must not detect'),
      );
      final fake =
          await executor.fake().execute(['--help']) as MambaSuccessResult;
      expect(output, fake.output);
      expect(output, contains('\x1b['));
      expect(stripAnsi(output), contains('Alpha beta gamma delta\nepsilon.'));
    });

    test(
      'a partial override retains automatic policy for the other field',
      () async {
        final output = await _productionHelp(
          Executor(
            'tool',
            'A tool.',
            '1.0.0',
            [],
            longDescription: 'Alpha beta gamma delta epsilon.',
            helpPresentation: HelpPresentation(width: 24),
          ),
          () => HelpTerminalCapabilities(stdoutIsTerminal: false),
        );
        expect(output, isNot(contains('\x1b')));
        expect(output, contains('Alpha beta gamma delta\nepsilon.'));
      },
    );

    test('custom delegating help remains authoritative', () async {
      final executor = Executor(
        'tool',
        'A tool.',
        '1.0.0',
        [],
        helpFormatter: _PlainBrandedHelp(),
        helpPresentation: HelpPresentation(color: true, width: 1),
      );
      final output = await _productionHelp(
        executor,
        () => throw StateError('must not detect'),
      );
      final fake =
          await executor.fake().execute(['--help']) as MambaSuccessResult;
      expect(output, fake.output);
      expect(output, startsWith('Brand\ntool'));
      expect(output, isNot(contains('\x1b')));
    });
    test(
      'production honors NO_COLOR presence and injected terminal width',
      () async {
        final executor = Executor(
          'tool',
          'A tool.',
          '1.0.0',
          [],
          longDescription: 'Alpha beta gamma delta epsilon.',
        );
        final output = await _productionHelp(
          executor,
          () => HelpTerminalCapabilities(
            stdoutIsTerminal: true,
            environment: {'NO_COLOR': ''},
            width: 24,
          ),
        );
        expect(output, isNot(contains('\x1b')));
        expect(output, contains('Alpha beta gamma delta\nepsilon.'));
      },
    );
    test(
      'fake help defaults to deterministic plain 80-column output',
      () async {
        final result = await Executor(
          'tool',
          'A tool.',
          '1.0.0',
          [],
          longDescription:
              'one two three four five six seven eight nine ten '
              'eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen',
        ).fake().execute(['--help']) as MambaSuccessResult;
        expect(result.output, isNot(contains('\x1b')));
        expect(
          result.output,
          contains(
            'one two three four five six seven eight nine ten eleven twelve thirteen fourteen\nfifteen sixteen seventeen eighteen',
          ),
        );
      },
    );
  });
  test(
    'retains caller-supplied executor configuration after validating it',
    () {
      final commands = <Command>[TestCommand('run', 'Run.')];
      final flags = <Flag<Object?>>[const BooleanFlag('trace')];
      final options = <Option<Object?>>[const FilePathOption('file')];
      final accessors = <AccessorListOption>[
        const AccessorListOption('config', [AccessorIntOption('port')]),
      ];
      final defaultPath = ['run'];
      final exitStatuses = <DocumentationExitStatus>[
        const DocumentationExitStatus(64, 'Invalid configuration.'),
      ];
      final examples = <DocumentationExample>[
        const DocumentationExample(literal: 'tool run'),
      ];
      final environmentVariables = <DocumentationEnvironmentVariable>[
        const DocumentationEnvironmentVariable('RIG_TOKEN', 'Access token.'),
      ];
      final files = <DocumentationFile>[
        const DocumentationFile('config.yaml', 'Configuration file.'),
      ];
      final references = <DocumentationReference>[
        DocumentationReference.manualPage(
          'tool-config',
          ManualSection.fileFormats,
        ),
      ];
      final additionalSections = <DocumentationSection>[
        const DocumentationSection('NOTES', 'Additional note.'),
      ];
      final authoredPages = <AuthoredManualPage>[
        const AuthoredManualPage(
          name: 'tool-config',
          section: ManualSection.fileFormats,
          shortDescription: 'Configuration format.',
        ),
      ];
      final executor = Executor(
        'tool',
        'Tool.',
        '1.0.0',
        commands,
        exitStatuses: exitStatuses,
        examples: examples,
        environmentVariables: environmentVariables,
        files: files,
        seeAlso: references,
        additionalSections: additionalSections,
        authoredPages: authoredPages,
        flags: flags,
        options: options,
        accessors: accessors,
        defaultCommandPath: defaultPath,
      );
      expect(identical(executor.commands, commands), isTrue);
      expect(identical(executor.flags, flags), isTrue);
      expect(identical(executor.options, options), isTrue);
      expect(identical(executor.accessors, accessors), isTrue);
      expect(identical(executor.exitStatuses, exitStatuses), isTrue);
      expect(identical(executor.examples, examples), isTrue);
      expect(
        identical(executor.environmentVariables, environmentVariables),
        isTrue,
      );
      expect(identical(executor.documentedFiles, files), isTrue);
      expect(identical(executor.seeAlso, references), isTrue);
      expect(
        identical(executor.additionalSections, additionalSections),
        isTrue,
      );
      expect(identical(executor.authoredPages, authoredPages), isTrue);
      expect(identical(executor.defaultCommandPath, defaultPath), isTrue);
    },
  );
  test(
    'owner retains default and injected scalar context across adapters',
    () async {
      for (final injected in <MambaContext?>[null, MambaContext()]) {
        final key = MambaContextKey<int>();
        final seen = <MambaContext>[];
        final counts = <int>[];
        final scope = _InputScope(
          [_ValueProbe()],
          observeContext: (context) {
            seen.add(context);
            final count = (context.get(key) ?? 0) + 1;
            context.set(key, MambaContextInt(count));
            counts.add(count);
          },
        );
        final owner = Executor('app', 'App.', '1.0.0', [
          scope,
        ], context: injected);
        await owner.fake().execute(['scope', 'run']);
        await owner.fake().execute(['scope', 'run']);
        expect(counts, [1, 2]);
        expect(seen.last, same(injected ?? seen.first));
      }
    },
  );

  test('reentrant execute can run an inner invocation', () async {
    late final Executor owner;
    var runs = 0;
    final command = _ValueProbe(
      action: (_, _) async {
        runs++;
        if (runs == 2) return 'inner';
        final result = await owner.fake().execute(['run']);
        expect((result as MambaSuccessResult).output, 'inner');
        return 'outer';
      },
    );
    owner = Executor('app', 'App.', '1.0.0', [command]);
    expect(
      (await owner.fake().execute(['run']) as MambaSuccessResult).output,
      'outer',
    );
    expect(runs, 2);
  });
  test(
    'required overrides invalidate inherited conflicts at construction',
    () async {
      for (final reverse in [false, true]) {
        final output = StringOption.withDefault('output', defaultValue: 'text');
        final requiredOutput = StringOption.required('output');
        final command = _ValueProbe(options: [requiredOutput]);
        final scope = _InputScope(
          [command],
          propagatedOptions: [output],
          propagatedFlags: [BooleanFlag('replace')],
          conflicts: reverse
              ? {
                  'replace': ['output'],
                }
              : {
                  'output': ['replace'],
                },
        );
        expect(
          () => Executor('app', 'App.', '1.0.0', [scope]),
          throwsA(
            isA<MambaRegistryError>().having(
              (error) => error.message,
              'message',
              contains('conflicts with required input --output'),
            ),
          ),
        );
        // Failed composition must leave every command reusable in a valid tree.
        expect(
          await _probeExecutor(command).execute(['run', '--output=text']),
          isA<MambaSuccessResult>(),
        );
      }
    },
  );

  test('required accessor leaf overrides invalidate inherited conflicts', () {
    final oldRoot = AccessorListOption('config', [
      AccessorListOption('auth', [
        AccessorStringOption.withDefault('token', defaultValue: 'old'),
      ]),
    ]);
    final root = AccessorListOption('config', [
      AccessorListOption('auth', [AccessorStringOption.required('token')]),
    ]);
    expect(
      () => Executor(
        'app',
        'App.',
        '1.0.0',
        [
          _InputScope(
            [
              _InputScope([
                _ValueProbe(accessors: [root]),
              ]),
            ],
            propagatedFlags: [BooleanFlag('replace')],
            conflicts: {
              'replace': ['config.auth.token'],
            },
          ),
        ],
        accessors: [oldRoot],
      ),
      throwsA(
        isA<MambaRegistryError>().having(
          (error) => error.message,
          'message',
          contains('conflicts with required input --config.auth.token'),
        ),
      ),
    );
  });

  test('inherited conflict identities survive overrides but never resurrect local names', () async {
    final shared = BooleanFlag('shared');
    final remote = StringOption('remote');
    final local = StringOption('local');
    final scope = _InputScope(
      [
        _ValueProbe(
          flags: [BooleanFlag('shared')],
          options: [StringOption('local')],
        ),
      ],
      propagatedFlags: [shared],
      options: [local],
      conflicts: {
        'shared': ['remote', 'local'],
      },
    );
    final executor = Executor(
      'app',
      'App.',
      '1.0.0',
      [scope],
      options: [remote],
    ).fake();
    expect(
      await executor.execute(['scope', 'run', '--shared', '--remote=x']),
      isA<MambaFailureResult>(),
    );
    expect(
      await executor.execute(['scope', 'run', '--shared', '--local=x']),
      isA<MambaSuccessResult>(),
    );
    expect(
      await executor.execute(['scope', '--shared', '--local=x']),
      isA<MambaFailureResult>(),
    );
  });

  test(
    'compatible accessor overrides preserve every ancestor container and leaf',
    () async {
      final oldLeaf = AccessorStringOption.withDefault(
        'token',
        defaultValue: 'old',
      );
      final oldNested = AccessorListOption('auth', [oldLeaf]);
      final oldRoot = AccessorListOption('config', [oldNested]);
      final leaf = AccessorStringOption.withDefault(
        'token',
        defaultValue: 'new',
      );
      final nested = AccessorListOption('auth', [
        leaf,
        AccessorIntOption.withDefault('port', defaultValue: 80),
      ]);
      final root = AccessorListOption('config', [nested]);
      final command = _ValueProbe(
        accessors: [root],
        action: (valueOf, _) {
          expect(valueOf(oldLeaf), 'new');
          expect(valueOf(oldNested), {'token': 'new', 'port': 80});
          expect(valueOf(oldRoot), valueOf(root));
          return 'compatible';
        },
      );
      final executor = Executor(
        'app',
        'App.',
        '1.0.0',
        [command],
        accessors: [oldRoot],
      ).fake();
      expect(
        (await executor.execute(['run']) as MambaSuccessResult).output,
        'compatible',
      );
    },
  );

  test(
    'owner context is shared across adapters after escaping Errors',
    () async {
      var calls = 0;
      final owner = Executor('app', 'App.', '1.0.0', [
        RetainingContextWriter([
          _ValueProbe(
            action: (_, _) {
              if (calls++ == 0) throw StateError('escaping');
              return 'reused';
            },
          ),
        ]),
      ]);
      final first = owner.fake();
      final second = owner.fake();
      await expectLater(first.execute(['retaining', 'run']), throwsStateError);
      expect(
        (await second.execute([
          'retaining',
          'run',
        ]) as MambaSuccessResult).output,
        'reused',
      );
    },
  );
  test('propagation includes its group and compatible retained handles read the override', () async {
    final ancestor = StringOption.withDefault(
      'label',
      defaultValue: 'ancestor',
      short: 'a',
    );
    final local = StringOption.withDefault(
      'label',
      defaultValue: 'local',
      short: 'l',
    );
    final group = _InputScope(
      [
        _ValueProbe(options: [local], action: (valueOf, _) => valueOf(local)),
      ],
      propagatedOptions: [ancestor],
      observe: (valueOf) => expect(valueOf(ancestor), 'local'),
    );
    final executor = Executor('app', 'Application.', '1.0.0', [group]).fake();
    expect(
      (await executor.execute(['scope', 'run']) as MambaSuccessResult).output,
      'local',
    );
    final direct = _InputScope([], propagatedOptions: [ancestor]);
    expect(
      await Executor('other', 'Application.', '1.0.0', [
        direct,
      ]).fake().execute(['scope', '--label=group']),
      isA<MambaSuccessResult>(),
    );
  });

  test('unconstrained sources reserve their required suffix', () async {
    final sources = RepeatedStringPositional('sources', max: 3);
    final destination = NormalPositional('destination');
    final executor = _probeExecutor(
      _ValueProbe(
        mandatoryPositionals: [sources, destination],
        action: (valueOf, _) => '${valueOf(sources)}:${valueOf(destination)}',
      ),
    );
    final result = await executor.execute(['run', 'a', 'out']);
    expect(result, isA<MambaSuccessResult>());
    expect((result as MambaSuccessResult).output, '[a]:out');
  });

  test(
    'bounded sources reserve a mandatory destination without backtracking',
    () async {
      final sources = RepeatedStringPositional(
        'sources',
        max: 3,
        regex: RegExp(r'.*\.txt'),
      );
      final destination = NormalPositional('destination');
      final executor = _probeExecutor(
        _ValueProbe(
          mandatoryPositionals: [sources, destination],
          action: (valueOf, _) =>
              '${valueOf(sources).join(',')} -> ${valueOf(destination)}',
        ),
      );
      expect(
        (await executor.execute([
          'run',
          'a.txt',
          'out/',
        ]) as MambaSuccessResult).output,
        'a.txt -> out/',
      );
      expect(
        (await executor.execute([
          'run',
          'a.txt',
          'b.txt',
          'c.txt',
          'out/',
        ]) as MambaSuccessResult).output,
        'a.txt,b.txt,c.txt -> out/',
      );
      for (final argv in [
        ['run', 'out/'],
        ['run', 'bad', 'out/'],
        ['run', 'a.txt', '--', 'out/'],
      ]) {
        expect(await executor.execute(argv), isA<MambaFailureResult>());
      }
    },
  );

  test('empty default repeats and nested accessor containers retain non-null values', () async {
    final picks = RepeatedChoicePositional.withDefault(
      'picks',
      choices: _Pick.values,
      defaultValue: <_Pick>[],
      max: 2,
    );
    final leaf = AccessorStringOption('token');
    final nested = AccessorListOption('auth', [leaf]);
    final root = AccessorListOption('config', [nested]);
    final executor = _probeExecutor(
      _ValueProbe(
        discretionaryPositionals: [picks],
        accessors: [root],
        action: (valueOf, _) {
          expect(valueOf(picks), isEmpty);
          expect(valueOf(nested), isEmpty);
          expect(valueOf(root), {'auth': <String, Object?>{}});
          expect(valueOf(leaf), isNull);
          expect(() => valueOf(picks).add(_Pick.one), throwsUnsupportedError);
          expect(
            () => valueOf(nested)['token'] = 'changed',
            throwsUnsupportedError,
          );
          return 'stored';
        },
      ),
    );
    final result = await executor.execute(['run']);
    expect(
      result,
      isA<MambaSuccessResult>(),
      reason: result is MambaFailureResult ? result.message : null,
    );
    expect((result as MambaSuccessResult).output, 'stored');
  });

  test('supplied strings remain one value, including empty content', () async {
    final label = StringOption.required('label');
    final executor = _probeExecutor(
      _ValueProbe(options: [label], action: (valueOf, _) => valueOf(label)),
    );
    for (final text in ['', 'two words', 'a\nb']) {
      final result = await executor.execute(['run', '--label', text]);
      expect(result, isA<MambaSuccessResult>());
      expect((result as MambaSuccessResult).output, text);
    }
  });

  test(
    'rejects equals attachment without a short name before execution',
    () async {
      var runs = 0;
      final executor = _probeExecutor(
        _ValueProbe(
          action: (_, _) {
            runs++;
            return 'executed';
          },
        ),
      );
      for (final argv in [
        ['run', '-='],
        ['run', '-=oops'],
        ['run', '-=oops', '--help'],
      ]) {
        expect(
          await executor.execute(argv),
          isA<MambaFailureResult>(),
          reason: '$argv',
        );
        expect(runs, 0);
      }
    },
  );

  test(
    'syntax owns option values, not content validators or controls',
    () async {
      final label = StringOption(
        'label',
        short: 'o',
        regex: RegExp(r'[\s\S]*'),
      );
      final executor = Executor(
        'app',
        'Application.',
        '1.0.0',
        [
          _ValueProbe(options: [label], action: (valueOf, _) => valueOf(label)),
        ],
        flags: [MambaPreparedFlags.verbose],
      ).fake();
      expect(
        await executor.execute(['run', '--label', '--help']),
        isA<MambaFailureResult>(),
      );
      for (final (argv, expected) in <(List<String>, String)>[
        (['--label=--help'], '--help'),
        (['-o=--help'], '--help'),
        (['-Vo=a=b'], 'a=b'),
        (['-Vo='], ''),
        (['-Vo', 'file'], 'file'),
        (['-o', 'two words'], 'two words'),
      ]) {
        final result = await executor.execute(['run', ...argv]);
        expect(result, isA<MambaSuccessResult>(), reason: '$argv');
        expect((result as MambaSuccessResult).output, expected);
      }
      for (final argv in [
        ['-ofile'],
        ['-V=file'],
        ['-xo=file'],
        ['-oo=file'],
        ['-hv=file'],
        ['-hx'],
      ]) {
        expect(
          await executor.execute(['run', ...argv]),
          isA<MambaFailureResult>(),
          reason: '$argv',
        );
      }
      expect(
        await executor.execute(['run', '-h', '--typo']),
        isA<MambaSuccessResult>(),
      );
      expect(
        await executor.execute(['run', '--typo', '-h']),
        isA<MambaFailureResult>(),
      );
    },
  );
  test(
    'syntax conflicts depend on explicit occurrences, including false flags',
    () async {
      final output = StringOption.withDefault('output', defaultValue: 'text');
      final replace = BooleanFlag('replace');
      final command = TestCommand(
        'run',
        'Run.',
        options: [output],
        flags: [replace],
        conflicts: {
          'output': ['replace'],
        },
      );
      final executor = Executor('app', 'App.', '1.0.0', [command]).fake();
      expect(
        await executor.execute(['run', '--replace']),
        isA<MambaSuccessResult>(),
      );
      expect(
        await executor.execute(['run', '--replace', '--output=text']),
        isA<MambaFailureResult>(),
      );
      final negative = TestCommand(
        'run',
        'Run.',
        flags: [BooleanFlag('cache', negatable: true), replace],
        conflicts: {
          'cache': ['replace'],
        },
      );
      final negativeExecutor = Executor('negative', 'App.', '1.0.0', [
        negative,
      ]).fake();
      expect(
        await negativeExecutor.execute(['run', '--no-cache', '--replace']),
        isA<MambaFailureResult>(),
      );
    },
  );
  test('a shared group receives help for its selected placement', () async {
    final shared = BareGroup([_ValueProbe()]);
    final executor = Executor('app', 'Application.', '1.0.0', [
      shared,
      _DefaultingNamedGroup([], [shared], 'outer'),
    ]).fake();
    for (final path in [
      ['git'],
      ['outer', 'git'],
    ]) {
      final result = await executor.execute(path);
      expect(result, isA<MambaSuccessResult>());
      expect(
        stripAnsi((result as MambaSuccessResult).output!),
        contains('app ${path.join(' ')}'),
      );
    }
  });
  test('command instances can be shared across configured executors', () async {
    final label = StringOption.required('label');
    final shared = _ValueProbe(
      options: [label],
      action: (valueOf, _) => valueOf(label),
    );
    final first = Executor('first', 'First.', '1.0.0', [shared]).fake();
    final second = Executor('second', 'Second.', '1.0.0', [
      BareGroup([shared]),
    ]).fake();
    expect(
      (await first.execute([
        'run',
        '--label',
        'first',
      ]) as MambaSuccessResult).output,
      'first',
    );
    expect(
      (await second.execute([
        'git',
        'run',
        '--label',
        'second',
      ]) as MambaSuccessResult).output,
      'second',
    );
  });

  test('one command instance can occupy multiple paths in a tree', () async {
    final label = StringOption.required('label');
    final shared = _ValueProbe(
      options: [label],
      action: (valueOf, _) => valueOf(label),
    );
    final executor = Executor('app', 'Application.', '1.0.0', [
      shared,
      BareGroup([shared]),
    ]).fake();
    expect(
      (await executor.execute([
        'run',
        '--label',
        'root',
      ]) as MambaSuccessResult).output,
      'root',
    );
    expect(
      (await executor.execute([
        'git',
        'run',
        '--label',
        'nested',
      ]) as MambaSuccessResult).output,
      'nested',
    );
  });

  test(
    'invalid descendants are rejected and command instances remain reusable',
    () async {
      final invalidTree = ResultCommand([]);
      expect(
        () => Executor('bad', 'Bad.', '1.0.0', [
          BareGroup([
            invalidTree,
            TestCommand(
              'bad',
              'Bad.',
              options: [DoubleOption('ratio', step: 0.1)],
            ),
          ]),
        ]),
        throwsA(isA<MambaRegistryError>()),
      );
      final valid = Executor('valid', 'Valid.', '1.0.0', [invalidTree]).fake();
      expect(
        (await valid.execute(['run']) as MambaSuccessResult).output,
        'output',
      );
    },
  );

  test(
    'owner allows cross-adapter overlap while another invocation is paused',
    () async {
      final command = _ControlledCommand();
      final owner = Executor('app', 'Application.', '1.0.0', [command]);
      final a = owner.fake();
      final b = owner.fake();
      final first = a.execute(['wait']);
      await command.entered.future;
      try {
        expect(
          (await b.execute(['wait']) as MambaSuccessResult).output,
          'done',
        );
      } finally {
        command.release.complete();
        await first;
      }
      expect((await first as MambaSuccessResult).output, 'done');
      expect((await b.execute(['wait']) as MambaSuccessResult).output, 'done');
    },
  );
  group('MambaException', () {
    test('uses a portable default exit code', () {
      expect(MambaException('failure').exitCode, 1);
    });
  });

  group('Command hooks', () {
    test('allows the default post-run hook', () async {
      final result = await Executor('tool', 'Tool.', '1.0.0', [
        DefaultPostHookCommand(),
      ]).fake().execute(['default-post']);

      expect(
        result,
        isA<MambaSuccessResult>().having(
          (value) => value.output,
          'output',
          'complete',
        ),
      );
    });
  });

  test('persistent hooks provide read-only context to command hooks', () async {
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      ContextWriter([ContextReader()]),
    ]).fake().execute(['context', 'read']);

    expect(result, isA<MambaSuccessResult>());
  });

  test('persistent post-hooks read supported context values without replacing them', () async {
    final context = MambaContext();
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      ContextWriter([ContextReader()]),
    ], context: context).fake().execute(['context', 'read']);

    expect(result, isA<MambaSuccessResult>());
    expect(context.get(_contextValue), 'available');
  });

  test('reusing an executor retains supported context values', () async {
    final executor = Executor('tool', 'Tool.', '1.0.0', [
      RetainingContextWriter([ContextReader()]),
    ]).fake();

    expect(
      await executor.execute(['retaining', 'read']),
      isA<MambaSuccessResult>(),
    );
    expect(
      await executor.execute(['retaining', 'read']),
      isA<MambaSuccessResult>(),
    );
  });

  test('developer errors escape execution', () async {
    final execution = Executor('tool', 'Tool.', '1.0.0', [
      InvalidContextWriter(),
    ]).fake().execute(['invalid', 'run']);

    await expectLater(execution, throwsArgumentError);
  });

  test('success has zero exit code and runs eligible hooks', () async {
    final events = <String>[];
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      ResultCommand(events),
    ]).fake().execute(['run']);
    expect(result, isA<MambaSuccessResult>());
    expect(result.exitCode, 0);
    expect(events, ['pre', 'run', 'post']);
  });
  test(
    'retains output and reports a post-hook failure after command success',
    () async {
      final events = <String>[];
      final result = await Executor('tool', 'Tool.', '1.0.0', [
        ResultCommand(events, failPost: true),
      ]).fake().execute(['run']);
      expect(
        result,
        isA<MambaFailureResult>()
            .having((value) => value.output, 'output', 'output')
            .having((value) => value.exitCode, 'exit code', 9)
            .having(
              (value) => value.error.phase,
              'error phase',
              MambaExecutionPhase.postRun,
            ),
      );
    },
  );
  test(
    'preserves command exit code and skips all post-hooks after run failure',
    () async {
      final events = <String>[];
      final result = await Executor('tool', 'Tool.', '1.0.0', [
        Persistent(events, [
          ResultCommand(events, failRun: true, failPost: true),
        ], failPost: true),
      ]).fake().execute(['group', 'run']);
      expect(
        result,
        isA<MambaFailureResult>()
            .having((value) => value.exitCode, 'exit code', 7)
            .having(
              (value) => value.error.phase,
              'error phase',
              MambaExecutionPhase.run,
            ),
      );
      expect(events, ['pre-group', 'pre', 'run']);
    },
  );
  test('skips every post-hook when a persistent pre-hook fails', () async {
    final events = <String>[];
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      Persistent(events, [
        Persistent(events, [ResultCommand(events)], failPre: true),
      ]),
    ]).fake().execute(['group', 'group', 'run']);
    expect(
      result,
      isA<MambaFailureResult>()
          .having((value) => value.exitCode, 'exit code', 6)
          .having(
            (value) => value.error.phase,
            'error phase',
            MambaExecutionPhase.prePersistentRun,
          ),
    );
    expect(events, ['pre-group', 'pre-group']);
  });

  test('validates failure result invariants and exception codes', () {
    expect(() => MambaException('bad', exitCode: 0), throwsArgumentError);
    final error = MambaExecutionException(
      phase: MambaExecutionPhase.run,
      exception: MambaException('failed'),
      stackTrace: StackTrace.current,
      commandPath: ['tool', 'run'],
    );
    expect(
      () => MambaFailureResult(exitCode: 0, error: error),
      throwsArgumentError,
    );
    final result = MambaFailureResult(
      exitCode: 1,
      error: error,
      output: 'output',
    );
    expect(result.error, same(error));
    expect(result.message, 'failed');
    expect(result.output, 'output');
  });

  test('advertises built-in flags but does not register prepared flags automatically', () async {
    final result = await Executor(
      'tool',
      'Tool.',
      '1.2.3',
      const [],
    ).fake().execute(['--help']);

    expect(
      result,
      isA<MambaSuccessResult>().having(
        (value) => stripAnsi(value.output!),
        'output',
        allOf(
          isNot(contains('--dry-run')),
          isNot(contains('--verbose')),
          contains('--help'),
          contains('--version'),
        ),
      ),
    );
  });

  test(
    'rejects unregistered prepared flags before running a command',
    () async {
      final executor = Executor('tool', 'Tool.', '1.0.0', [
        _ValueProbe(action: (_, _) => fail('The command must not run.')),
      ]).fake();
      for (final spelling in ['--verbose', '-V', '--dry-run']) {
        final result = await executor.execute(['run', spelling]);
        expect(result, isA<MambaFailureResult>());
        expect(
          (result as MambaFailureResult).error.phase,
          MambaExecutionPhase.parse,
        );
      }
    },
  );

  test(
    'makes an explicitly registered verbose flag available to commands',
    () async {
      final executor = Executor(
        'tool',
        'Tool.',
        '1.0.0',
        [
          _ValueProbe(
            action: (valueOf, _) => '${valueOf(MambaPreparedFlags.verbose)}',
          ),
        ],
        flags: [MambaPreparedFlags.verbose],
      ).fake();
      expect(
        (await executor.execute(['run']) as MambaSuccessResult).output,
        '0',
      );
      expect(
        (await executor.execute([
          '-VV',
          'run',
          '--verbose',
        ]) as MambaSuccessResult).output,
        '3',
      );
    },
  );

  test('makes a registered dry-run flag available to commands', () async {
    final result = await Executor(
      'tool',
      'Tool.',
      '1.2.3',
      [DryRunFlagReader()],
      flags: [MambaPreparedFlags.dryRun],
    ).fake().execute(['read-flags', '--dry-run']);

    expect(
      result,
      isA<MambaSuccessResult>().having(
        (value) => value.output,
        'output',
        'true',
      ),
    );
  });

  for (final spelling in ['--version', '-v']) {
    test('renders the application version for $spelling', () async {
      final events = <String>[];
      final result = await Executor('tool', 'Tool.', '1.2.3', [
        ResultCommand(events),
      ]).fake().execute([spelling]);
      expect(
        result,
        isA<MambaSuccessResult>().having(
          (value) => value.output,
          'output',
          'tool 1.2.3',
        ),
      );
      expect(events, isEmpty);
    });
  }

  test('renders application help with the version', () async {
    final result = await Executor(
      'tool',
      'Tool.',
      '1.2.3',
      const [],
    ).fake().execute(['--help', '--version']);

    expect(
      result,
      isA<MambaSuccessResult>().having(
        (value) => stripAnsi(value.output!),
        'output',
        startsWith('tool 1.2.3\n\ntool'),
      ),
    );
  });

  group('input diagnostics', () {
    test('URL conversion failures retain parse metadata without leaking URL text', () async {
      final endpoint = UrlOption('endpoint', allowedSchemes: ['https']);
      const userInfo = 'test-user:test-password';
      final result =
          await Executor('tool', 'Tool.', '1.0.0', [
            TestCommand('run', 'Run.', options: [endpoint]),
          ]).fake().execute([
            'run',
            '--endpoint=http://$userInfo@example.com/private?token=test-token',
          ]);
      expect(
        result,
        isA<MambaFailureResult>()
            .having(
              (value) => value.error.phase,
              'phase',
              MambaExecutionPhase.parse,
            )
            .having((value) => value.error.commandPath, 'path', ['tool', 'run'])
            .having(
              (value) => value.error.exception.message,
              'message',
              'Invalid URL for --endpoint.',
            )
            .having((value) => value.error.exception.exitCode, 'exit code', 1),
      );
    });
  });

  test('reports the resolved command path for parse failures', () async {
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      Persistent(<String>[], [ResultCommand(<String>[])]),
    ]).fake().execute(['group', 'run', '--unknown']);
    expect(
      result,
      isA<MambaFailureResult>()
          .having(
            (value) => value.error.phase,
            'error phase',
            MambaExecutionPhase.parse,
          )
          .having((value) => value.error.commandPath, 'error path', [
            'tool',
            'group',
            'run',
          ]),
    );
  });

  group('version validation', () {
    test('rejects versions that are not semantic versions', () {
      expect(
        () => Executor('tool', 'Tool.', '1.2', const []),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test('accepts complete SemVer and rejects malformed identifiers', () {
      expect(
        () => Executor('tool', 'Tool.', '1.0.0-beta+build.2', const []),
        returnsNormally,
      );
      for (final version in [
        '01.0.0',
        '1.0.0-alpha..beta',
        '1.0.0-01',
        '1.0.0+',
      ]) {
        expect(
          () => Executor('tool', 'Tool.', version, const []),
          throwsA(isA<MambaRegistryError>()),
        );
      }
    });
  });

  test('uses its default command when no arguments are supplied', () async {
    final events = <String>[];
    final result = await Executor(
      'tool',
      'Tool.',
      '1.0.0',
      [DefaultCommand(events)],
      defaultCommandPath: ['default'],
    ).fake().execute([]);

    expect(result, isA<MambaSuccessResult>());
    expect(events, ['run']);
  });

  test("resolves a nested group's own default sub-command", () async {
    final events = <String>[];
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      _DefaultingNamedGroup(events, [
        _DefaultingNamedGroup(
          events,
          [_LeafNamed(events, 'leaf')],
          'inner',
          defaultSubCommandPath: ['leaf'],
        ),
        _DefaultingNamedGroup(events, [_LeafNamed(events, 'leaf')], 'sibling'),
      ], 'outer'),
    ]).fake().execute(['outer', 'inner']);

    expect(result, isA<MambaSuccessResult>());
    expect(events, ['leaf']);
  });

  test('root and group defaults parse the leaf and run its hooks', () async {
    for (final (executor, arguments) in [
      (
        Executor(
          'tool',
          'Tool.',
          '1.0.0',
          [CountCommand(<String>[])],
          defaultCommandPath: ['count-command'],
        ),
        <String>[],
      ),
      (
        Executor('tool', 'Tool.', '1.0.0', [
          DefaultingGroup(
            [CountCommand(<String>[])],
            defaultSubCommandPath: ['count-command'],
          ),
        ]),
        <String>['git'],
      ),
    ]) {
      final events = (executor.commands.first is CountCommand
          ? (executor.commands.first as CountCommand).events
          : ((executor.commands.first as GroupCommand).commands.first
                    as CountCommand)
                .events);
      expect(
        await executor.fake().execute(arguments),
        isA<MambaSuccessResult>(),
      );
      expect(events, ['pre:3', 'run:3', 'post']);
    }
  });

  test(
    'defaults bind positionals supplied after every command token',
    () async {
      final file = NormalPositional('file');
      final positionalLeaf = _PositionalLeaf(file);
      for (final (executor, arguments) in [
        (
          Executor(
            'tool',
            'Tool.',
            '1.0.0',
            [positionalLeaf],
            defaultCommandPath: ['positional-leaf'],
          ),
          <String>['file.txt'],
        ),
        (
          Executor('tool', 'Tool.', '1.0.0', [
            DefaultingGroup(
              [positionalLeaf],
              defaultSubCommandPath: ['positional-leaf'],
            ),
          ]),
          <String>['git', 'file.txt'],
        ),
      ]) {
        expect(
          await executor.fake().execute(arguments),
          isA<MambaSuccessResult>(),
        );
        expect(positionalLeaf.seen, ['file.txt']);
        positionalLeaf.seen.clear();
      }
    },
  );

  test(
    'chains root and group defaults while respecting typed-path help',
    () async {
      final events = <String>[];
      final executor = Executor(
        'tool',
        'Tool.',
        '1.0.0',
        [
          DefaultingGroup(
            [CountCommand(events)],
            defaultSubCommandPath: ['count-command'],
          ),
        ],
        defaultCommandPath: ['git'],
      ).fake();
      expect(
        await executor.execute(['--count', '9']),
        isA<MambaSuccessResult>(),
      );
      expect(events, ['pre:9', 'run:9', 'post']);
      events.clear();
      expect(
        await executor.execute(['--count', '-2']),
        isA<MambaSuccessResult>(),
      );
      expect(events, ['pre:-2', 'run:-2', 'post']);
      events.clear();
      expect(
        await executor.execute(['git', '--count', '7']),
        isA<MambaSuccessResult>(),
      );
      expect(events, ['pre:7', 'run:7', 'post']);
      events.clear();
      final rootHelp = await executor.execute(['--help']) as MambaSuccessResult;
      final groupHelp =
          await executor.execute(['git', '--help']) as MambaSuccessResult;
      expect(stripAnsi(rootHelp.output!), contains('tool'));
      expect(stripAnsi(groupHelp.output!), contains('tool git'));
      expect(events, isEmpty);
    },
  );

  group('default command paths', () {
    test('refuses a default path that ends at a group', () {
      expect(
        () => Executor(
          'tool',
          'Tool.',
          '1.0.0',
          [
            TestGroupCommand('group', [
              TestCommand('run', 'Run command.'),
            ], 'Group command.'),
          ],
          defaultCommandPath: ['group'],
        ),
        throwsA(
          isA<MambaRegistryError>().having(
            (error) => error.message,
            'message',
            contains('must end at an executable command'),
          ),
        ),
      );
    });

    test('validates a default on a group nested inside another', () {
      expect(
        () => Executor(
          'tool',
          'Tool.',
          '1.0.0',
          [
            TestGroupCommand('outer', [
              TestGroupCommand('inner', [
                TestCommand('run', 'Run command.'),
              ], 'Inner group.'),
            ], 'Outer group.'),
          ],
          defaultCommandPath: ['outer', 'inner'],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });
  });

  group('command paths that repeat a name', () {
    test('runs a child command named after the application', () async {
      final path = <String>[];
      final executor = Executor('tool', 'Tool.', '1.0.0', [
        PathRecordingCommand(path, 'tool'),
      ]).fake();

      for (final args in [
        ['tool'],
      ]) {
        final result = await executor.execute(List<String>.of(args));

        expect(result, isA<MambaSuccessResult>(), reason: 'invocation $args');
        expect(path, ['tool'], reason: 'invocation $args');
        path.clear();
      }
    });

    test('rejects a repeated name once the command has been named', () async {
      final path = <String>[];
      final executor = Executor('tool', 'Tool.', '1.0.0', [
        PathRecordingCommand(path, 'tool'),
      ]).fake();

      final result = await executor.execute(['tool', 'tool']);

      expect(result, isA<MambaFailureResult>());
      expect(path, isEmpty);
    });

    test('rejects a token that names nothing after the leaf', () async {
      final path = <String>[];
      final executor = Executor('tool', 'Tool.', '1.0.0', [
        PathRecordingCommand(path, 'tool'),
      ]).fake();

      final result = await executor.execute(['tool', 'tool', 'tool']);

      expect(result, isA<MambaFailureResult>());
      expect(path, isEmpty);
    });

    test('runs a leaf named after an ancestor', () async {
      final path = <String>[];
      final executor = Executor('tool', 'Tool.', '1.0.0', [
        PathRecordingGroup(path, [PathRecordingCommand(path, 'tool')], 'tool'),
      ]).fake();

      final result = await executor.execute(['tool', 'tool']);

      expect(result, isA<MambaSuccessResult>());
      expect(path, ['tool']);
    });

    test(
      'rejects a leading application name with the rule that explains it',
      () async {
        final path = <String>[];
        final executor = Executor('tool', 'Tool.', '1.0.0', [
          PathRecordingCommand(path, 'run'),
        ]).fake();

        final result = await executor.execute(['tool', 'run']);

        expect(result, isA<MambaFailureResult>());
        expect(path, isEmpty);
        expect(
          result,
          isA<MambaFailureResult>().having(
            (failure) => failure.error.exception.message,
            'message',
            contains('never begins with the application name'),
          ),
        );
      },
    );
  });

  test('does not treat a default input value as an explicit command', () async {
    final executor = Executor(
      'tool',
      'Tool.',
      '1.0.0',
      [LabelCommand(), DefaultCommand(<String>[])],
      defaultCommandPath: ['label-command'],
    ).fake();
    final result = await executor.execute(['--label', 'default']);
    expect(
      result,
      isA<MambaSuccessResult>().having(
        (value) => value.output,
        'output',
        'default',
      ),
    );
  });

  test(
    'does not confuse a default command option value with a version flag',
    () async {
      final executor = Executor(
        'tool',
        'Tool.',
        '1.0.0',
        [LabelCommand()],
        defaultCommandPath: ['label-command'],
      ).fake();
      final result = await executor.execute(['--label=-v']);
      expect(
        result,
        isA<MambaSuccessResult>().having(
          (value) => value.output,
          'output',
          '-v',
        ),
      );
    },
  );

  test('rejects invalid group default paths when building the executor', () {
    expect(
      () => Executor('tool', 'Tool.', '1.0.0', [
        DefaultingGroup(
          [CountCommand(<String>[])],
          defaultSubCommandPath: ['missing'],
        ),
      ]),
      throwsA(isA<MambaRegistryError>()),
    );
  });

  test('renders help when no command is selected', () async {
    final result = await Executor(
      'tool',
      'Tool.',
      '1.0.0',
      const [],
    ).fake().execute([]);

    expect(
      result,
      isA<MambaSuccessResult>().having(
        (value) => stripAnsi(value.output!),
        'output',
        startsWith('tool'),
      ),
    );
  });

  test('renders a group help when no child command is selected', () async {
    final events = <String>[];
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      BareGroup([ResultCommand(events)]),
    ]).fake().execute(['git']);

    expect(
      stripAnsi((result as MambaSuccessResult).output!),
      allOf(contains('tool git'), contains('Runs.')),
    );
    expect(events, isEmpty);
  });

  test('runs a group that names a default sub command path', () async {
    final events = <String>[];
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      DefaultingGroup([ResultCommand(events)], defaultSubCommandPath: ['run']),
    ]).fake().execute(['git']);

    expect(events, ['pre', 'run', 'post']);
    expect((result as MambaSuccessResult).output, 'output');
  });

  test('records non-Mamba hook errors', () async {
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      ResultCommand(<String>[], failPre: true),
    ]).fake().execute(['run']);

    expect(
      result,
      isA<MambaFailureResult>()
          .having((value) => value.message, 'message', 'Exception: pre failed')
          .having(
            (value) => value.error.phase,
            'error phase',
            MambaExecutionPhase.preRun,
          ),
    );
  });

  test('runs commands selected by an alias', () async {
    final events = <String>[];
    final result = await Executor('tool', 'Tool.', '1.0.0', [
      DefaultCommand(events),
    ]).fake().execute(['d']);

    expect(result, isA<MambaSuccessResult>());
    expect(events, ['run']);
  });

  test('makes executor accessors available to commands', () async {
    final configuration = AccessorListOption('config', [
      AccessorStringOption.required('host'),
    ]);
    final executor = Executor(
      'tool',
      'Tool.',
      '1.0.0',
      [GlobalAccessorCommand(configuration)],
      accessors: [configuration],
    ).fake();

    for (final arguments in [
      ['--config.host', 'localhost', 'read-config'],
      ['read-config', '--config.host', 'localhost'],
    ]) {
      final result = await executor.execute(arguments);

      expect(
        result,
        isA<MambaSuccessResult>().having(
          (value) => value.output,
          'output',
          'localhost',
        ),
      );
    }
  });

  test(
    'a shared completion command uses its latest configured registry',
    () async {
      var script = '';
      final completion = CompletionCommand(
        createFile: (_, contents) => script = contents,
      );
      Executor('first', 'First.', '1.0.0', [], completionCommand: completion);
      final second = Executor(
        'second',
        'Second.',
        '1.0.0',
        [],
        completionCommand: completion,
      ).fake();
      final result = await second.execute(['completion', 'powershell']);
      expect(result, isA<MambaSuccessResult>());
      expect(script, contains("-CommandName 'second'"));
    },
  );

  test('assigns completion commands their root registry', () {
    final completion = CompletionCommand(createFile: (_, _) {});

    Executor(
      'tool',
      'Tool.',
      '1.0.0',
      [],
      completionCommand: completion,
    ).fake();

    expect(completion.registryRecord.name, 'tool');
  });

  test(
    'executes a completion command supplied as an executor property',
    () async {
      var script = '';
      final result = await Executor(
        'tool',
        'Tool.',
        '1.0.0',
        [],
        completionCommand: CompletionCommand(
          createFile: (_, contents) => script = contents,
        ),
      ).fake().execute(['completion', 'powershell']);

      expect(result, isA<MambaSuccessResult>());
      expect(script, contains("-CommandName 'tool'"));
    },
  );

  group('executor-owned integrations', () {
    test('install application commands before completion and manual', () {
      final manual = ManualCommand.preset();

      Executor(
        'tool',
        'Tool.',
        '1.0.0',
        [TestCommand('run', 'Run.')],
        completionCommand: CompletionCommand(createFile: (_, _) {}),
        manualCommand: manual,
      );

      expect(manual.registryRecord.commands!.map((command) => command.name), [
        'run',
        'completion',
        'manual',
      ]);
    });

    test('uses natural collision validation after inserting integrations', () {
      expect(
        () => Executor('tool', 'Tool.', '1.0.0', [
          TestCommand('completion', 'Application completion.'),
        ], completionCommand: CompletionCommand(createFile: (_, _) {})),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test(
      'does not reserve integration spellings while integrations are absent',
      () async {
        final result = await Executor('tool', 'Tool.', '1.0.0', [
          TestCommand('completion', 'Application completion.'),
          TestCommand('manual', 'Application manual.'),
        ]).fake().execute(['manual']);

        expect(result, isA<MambaSuccessResult>());
      },
    );

    test('a root default path may select the completion integration', () async {
      var script = '';
      final result = await Executor(
        'tool',
        'Tool.',
        '1.0.0',
        [],
        completionCommand: CompletionCommand(
          createFile: (_, contents) => script = contents,
        ),
        defaultCommandPath: const ['completion'],
      ).fake().execute(['powershell']);

      expect(result, isA<MambaSuccessResult>());
      expect(script, contains("-CommandName 'tool'"));
    });

    test('a root default path may select the manual integration', () async {
      final directory = tempDirectory('mamba_default_manual_');
      final result = await Executor(
        'tool',
        'Tool.',
        '1.0.0',
        [],
        manualCommand: ManualCommand.preset(),
        defaultCommandPath: const ['manual'],
      ).fake().execute(['--output-root', directory.path]);

      expect(result, isA<MambaSuccessResult>());
      expect(File('${directory.path}/man1/tool.1').existsSync(), isTrue);
    });

    test('completion artifacts and manual pages document each other', () async {
      final directory = tempDirectory('mamba_cross_documented_');
      var script = '';
      final executor = Executor(
        'tool',
        'Tool.',
        '1.0.0',
        [],
        completionCommand: CompletionCommand(
          createFile: (_, contents) => script = contents,
        ),
        manualCommand: ManualCommand.preset(),
      ).fake();

      final completion = await executor.execute(['completion', 'powershell']);
      expect(completion, isA<MambaSuccessResult>());
      expect(script, contains('manual'));

      final manual = await executor.execute([
        'manual',
        '--output-root',
        directory.path,
      ]);
      expect(manual, isA<MambaSuccessResult>());
      expect(
        File('${directory.path}/man1/tool-completion.1').existsSync(),
        isTrue,
      );
      expect(File('${directory.path}/man1/tool-manual.1').existsSync(), isTrue);
    });

    test(
      'subclasses may customize integration metadata and behavior',
      () async {
        final result = await Executor(
          'tool',
          'Tool.',
          '1.0.0',
          [],
          completionCommand: _CustomCompletionCommand(createFile: (_, _) {}),
        ).fake().execute(['finish', 'powershell']);

        expect(
          result,
          isA<MambaSuccessResult>().having(
            (value) => value.output,
            'output',
            startsWith('custom:Created completion powershell'),
          ),
        );
      },
    );
  });

  group('bounded buffered standard input', () {
    test('validates limits synchronously before execution', () {
      for (final limit in [0, -1, -33554432]) {
        expect(
          () => Executor(
            'tool',
            'Tool.',
            '1.0.0',
            [],
            standardInputLimitBytes: limit,
          ),
          throwsA(
            isA<ArgumentError>().having(
              (error) => error.name,
              'name',
              'standardInputLimitBytes',
            ),
          ),
        );
      }
    });

    test(
      'accepts exactly the default 32 MiB but rejects one more byte',
      () async {
        final executor = Executor('tool', 'Tool.', '1.0.0', [
          ResultCommand([]),
        ]);
        expect(executor.standardInputLimitBytes, 33554432);
        final exact = await executor
            .fake(standardInput: ProcessedStandardInput(Uint8List(33554432)))
            .execute(['run']);
        expect(exact, isA<MambaSuccessResult>());
        final overflow = await executor
            .fake(standardInput: ProcessedStandardInput(Uint8List(33554433)))
            .execute(['run']);
        expect(
          overflow,
          isA<MambaFailureResult>().having(
            (value) => value.message,
            'message',
            contains('33554432 bytes'),
          ),
        );
      },
    );

    test(
      'accepts a raised cap and explicit unlimited above the default',
      () async {
        final input = ProcessedStandardInput(Uint8List(33554433));
        for (final limit in [33554433, null]) {
          final executor = Executor('tool', 'Tool.', '1.0.0', [
            ResultCommand([]),
          ], standardInputLimitBytes: limit);
          expect(
            await executor.fake(standardInput: input).execute(['run']),
            isA<MambaSuccessResult>(),
          );
        }
      },
    );

    test(
      'accepts exactly a custom cap and preserves empty versus absent input',
      () async {
        final executor = Executor('tool', 'Tool.', '1.0.0', [
          InputCommand(),
        ], standardInputLimitBytes: 2);
        for (final (input, expected) in <(ProcessedStandardInput?, String?)>[
          (const ProcessedStandardInput([104, 105]), 'hi'),
          (const ProcessedStandardInput([]), ''),
          (null, null),
        ]) {
          final result = await executor.fake(standardInput: input).execute([
            'input',
          ]);
          expect(
            result,
            isA<MambaSuccessResult>().having(
              (value) => value.output,
              'output',
              expected,
            ),
          );
        }
      },
    );

    test('fake execution never connects process input or delivery', () async {
      await IOOverrides.runZoned(
        () async {
          final result =
              await Executor('tool', 'Tool.', '1.0.0', [InputCommand()])
                  .fake(standardInput: const ProcessedStandardInput([104, 105]))
                  .execute(['input']);
          expect(
            result,
            isA<MambaSuccessResult>().having(
              (value) => value.output,
              'output',
              'hi',
            ),
          );
        },
        stdin: () => throw StateError('real stdin accessed'),
        stdout: () => throw StateError('real stdout accessed'),
        stderr: () => throw StateError('real stderr accessed'),
      );
    });

    test(
      'does not check fake input when controls or commands do not use it',
      () async {
        final events = <String>[];
        final executor = Executor(
          'tool',
          'Tool.',
          '1.0.0',
          [ResultCommand(events), DefaultCommand(events)],
          standardInputLimitBytes: 1,
        ).fake(standardInput: const ProcessedStandardInput([1, 2]));
        for (final args in [
          ['run', '--help'],
          ['run', '--version'],
          ['default'],
        ]) {
          expect(await executor.execute(args), isA<MambaSuccessResult>());
        }
        expect(events, ['run']);
      },
    );

    test(
      'persistent failure wins over overflow before input collection',
      () async {
        final events = <String>[];
        final result =
            await Executor('tool', 'Tool.', '1.0.0', [
                  Persistent(events, [ResultCommand(events)], failPre: true),
                ], standardInputLimitBytes: 1)
                .fake(standardInput: const ProcessedStandardInput([1, 2]))
                .execute(['group', 'run']);
        expect(
          result,
          isA<MambaFailureResult>().having(
            (value) => value.error.phase,
            'phase',
            MambaExecutionPhase.prePersistentRun,
          ),
        );
        expect(events, ['pre-group']);
      },
    );

    test('strict lazy UTF-8 decoding remains a recoverable failure', () async {
      final result =
          await Executor(
            'tool',
            'Tool.',
            '1.0.0',
            [InputCommand()],
            standardInputLimitBytes: 1,
          ).fake(standardInput: const ProcessedStandardInput([255])).execute([
            'input',
          ]);
      expect(
        result,
        isA<MambaFailureResult>().having(
          (value) => value.error.phase,
          'phase',
          MambaExecutionPhase.run,
        ),
      );
    });

    test(
      'overflow fails in preRun after persistent setup and skips later hooks',
      () async {
        final events = <String>[];
        final result =
            await Executor('tool', 'Tool.', '1.0.0', [
                  Persistent(events, [ResultCommand(events)]),
                ], standardInputLimitBytes: 2)
                .fake(standardInput: const ProcessedStandardInput([1, 2, 3]))
                .execute(['group', 'run']);

        expect(
          result,
          isA<MambaFailureResult>()
              .having(
                (value) => value.error.phase,
                'phase',
                MambaExecutionPhase.preRun,
              )
              .having((value) => value.error.commandPath, 'path', [
                'tool',
                'group',
                'run',
              ])
              .having((value) => value.exitCode, 'exitCode', 1)
              .having((value) => value.message, 'message', contains('2 bytes')),
        );
        expect(events, ['pre-group']);
      },
    );
  });

  test('delivers standard input through the fake executor', () async {
    const input = ProcessedStandardInput([104, 105]);

    final result = await Executor('tool', 'Tool.', '1.0.0', [
      InputCommand(),
    ]).fake(standardInput: input).execute(['input']);

    expect(
      result,
      isA<MambaSuccessResult>().having((value) => value.output, 'output', 'hi'),
    );
  });

  test(
    'creates the system process adapter without accessing process streams',
    () {
      final executor = Executor('tool', 'Tool.', '1.0.0', const []).create();

      expect(executor, isA<MambaExecutor<void>>());
    },
  );

  test('identifies closed pipe errors without reading process streams', () {
    expect(
      isClosedPipeFileSystemException(
        FileSystemException('write', '', OSError('Broken pipe', 32)),
      ),
      isTrue,
    );
    expect(
      isClosedPipeFileSystemException(FileSystemException('write')),
      isFalse,
    );
  });
}
