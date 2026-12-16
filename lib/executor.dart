import 'dart:async';
import 'dart:io';

import 'package:mamba/command.dart';
import 'package:mamba/context.dart';
import 'package:mamba/errors.dart';
import 'package:mamba/help_formatter.dart';
import 'package:mamba/parser.dart';
import 'package:mamba/registry.dart';
import 'package:mamba/src/semantic_version.dart';
import 'package:mamba/src/integration_command.dart';
import 'package:mamba/src/system_process.dart' as system_process;

/// A non-fatal migration diagnostic for one explicit deprecated command alias.
///
/// The canonical [commandPath] includes the application name. A repeated alias
/// spelling in a nested path produces a separate warning for each occurrence.
final class MambaAliasWarning(
  /// The deprecated spelling used by this explicit command token.
  final String alias,
  List<String> commandPath,

  /// The zero-based index of the command token in the original argv list.
  final int tokenIndex,
) {
  /// The immutable canonical replacement path at this command token.
  final List<String> commandPath = List.unmodifiable(commandPath);

  /// The standard plain-text diagnostic, independent of failure formatting.
  String get message =>
      'Warning: command alias "$alias" is deprecated; '
      'use "${commandPath.join(' ')}" instead.';
}

/// The success or recoverable failure returned by [Executor.fake].
///
/// A result describes Mamba's output delivery, not captured application effects.
/// Configuration errors and Dart [Error]s are not converted into these results.
sealed class MambaExecutionResult {
  new({List<MambaAliasWarning> warnings = const []})
    : warnings = List.unmodifiable(warnings);

  /// Immutable non-fatal diagnostics, separate from output and any failure.
  ///
  /// Only explicitly selected deprecated command aliases generate warnings.
  final List<MambaAliasWarning> warnings;

  /// The process status: zero on success and nonzero on failure.
  int get exitCode;
}

/// A successful invocation, including help and version requests.
final class MambaSuccessResult extends MambaExecutionResult {
  /// Records optional output without adding a newline.
  new(this.output, {super.warnings});

  /// Text returned by the command or controls, or `null` for no output.
  final String? output;
  @override
  int get exitCode => 0;
}

/// A recoverable invocation failure with phase, path, and stack-trace metadata.
///
/// [output] may be non-null when the command succeeded but a post-hook failed.
/// The first observed persistent post-hook exception owns the failure result;
/// other concurrent hooks may still be running after it is returned.
final class MambaFailureResult extends MambaExecutionResult {
  /// Records a failure; [exitCode] must be nonzero.
  ///
  /// Executor-produced statuses come from [MambaException.exitCode].
  new({
    required this.exitCode,
    required this.error,
    this.output,
    super.warnings,
  }) {
    if (exitCode == 0) {
      throw ArgumentError.value(exitCode, 'exitCode', 'must be non-zero');
    }
  }
  @override
  final int exitCode;

  /// Successful command output retained when a subsequent post-hook fails.
  final String? output;

  /// The failure that determined this result's message and exit status.
  final MambaExecutionException error;

  /// The user-facing message from the normalized exception.
  String get message => error.exception.message;
}

/// The lifecycle phase in which a recoverable invocation exception occurred.
enum MambaExecutionPhase {
  /// Command-path resolution or input parsing and validation.
  parse,

  /// Sequential setup by a group on the selected command path.
  prePersistentRun,

  /// Setup by the selected command.
  preRun,

  /// The selected command's application behavior.
  run,

  /// Success-only post-processing by the selected command.
  postRun,

  /// The concurrent persistent post-hook batch.
  postPersistentRun,
}

/// A recoverable exception annotated with its lifecycle phase and command path.
///
/// A thrown [MambaException] is retained as [exception]. Other caught exceptions
/// are normalized to a [MambaException] using their string representation and
/// status 1; their original stack trace remains available. Dart [Error]s escape
/// execution instead of being wrapped.
final class MambaExecutionException implements Exception {
  new({
    required this.phase,
    required this.exception,
    required this.stackTrace,
    required List<String> commandPath,
  }) : commandPath = List.unmodifiable(commandPath);

  /// The phase that failed.
  final MambaExecutionPhase phase;

  /// The retained or normalized user-facing exception.
  final MambaException exception;

  /// The stack trace captured at the original throw site.
  final StackTrace stackTrace;

  /// The immutable canonical path including the application name.
  ///
  /// A persistent-hook failure identifies its owning group, not the selected
  /// leaf. Failures before command resolution identify the application root.
  final List<String> commandPath;
}

/// Internal detection of operating-system closed-pipe failures.
///
/// This helper is not exported by `package:mamba/mamba.dart`.
bool isClosedPipeFileSystemException(FileSystemException error) =>
    system_process.isClosedPipeFileSystemException(error);

/// A configured execution adapter for returned results or process delivery.
abstract interface class MambaExecutor<T> {
  /// Executes already-tokenized [args], excluding the executable name.
  ///
  /// Recoverable exceptions produce [MambaFailureResult] through a fake adapter,
  /// or stderr and a nonzero process status through a production adapter. Dart
  /// [Error]s escape. Calls may overlap or reenter; command instances and context
  /// are shared, so applications must coordinate mutable state and effects.
  Future<T> execute(List<String> args);
}

/// A snapshot of process capabilities used only for automatic help presentation.
///
/// Inject a resolver into [Executor.create] to supply a terminal host or test.
final class HelpTerminalCapabilities {
  new({
    required this.stdoutIsTerminal,
    Map<String, String> environment = const {},
    this.width,
  }) : environment = Map.unmodifiable(environment);

  /// Whether standard output is connected to a terminal.
  final bool stdoutIsTerminal;

  /// The process environment; presence of `NO_COLOR` disables automatic color.
  final Map<String, String> environment;

  /// Terminal columns, or `null` when unavailable. Nonpositive values fall back.
  final int? width;
}

HelpTerminalCapabilities _systemHelpCapabilities() {
  final terminal = stdout.hasTerminal;
  int? width;
  if (terminal) {
    try {
      width = stdout.terminalColumns;
    } on StdoutException {
      // An attached terminal does not necessarily report dimensions.
    } on FileSystemException {
      // Some hosts cannot query terminal dimensions.
    }
  }
  return HelpTerminalCapabilities(
    stdoutIsTerminal: terminal,
    environment: Platform.environment,
    width: width,
  );
}

/// Configures commands and explicitly registered global inputs.
///
/// Built-in help and version flags are automatic [Parser] controls, not
/// registered declarations. No ordinary flags are registered by default;
/// prepared flags and application-defined flags must be registered explicitly.
///
/// Construction validates the entire command tree and default paths and throws
/// [MambaRegistryError] synchronously for invalid declarations. The version must
/// be a Semantic Version 2.0.0 string, such as `1.2.3` or `1.2.3-beta.1`.
///
/// Adapters created by [fake] and [create] share this configuration's retained
/// context and command instances. State is not reset between invocations. Use
/// fresh commands and context in separate configurations for isolation.
final class Executor {
  /// Configures an application and validates its command tree before execution.
  /// Supplied configuration lists are retained directly; prefer const lists and
  /// do not mutate configuration after construction.
  new(
    this.name,
    this.shortDescription,
    String version,
    this.commands, {
    this.longDescription,
    this.exitStatuses,
    this.examples,
    this.environmentVariables,
    this.seeAlso,
    this.additionalSections,
    this.authoredPages,
    List<DocumentationFile>? files,
    List<AccessorListOption>? accessors,
    List<Flag<Object?>>? flags,
    List<Option<Object?>>? options,
    this.defaultCommandPath,
    this.completionCommand,
    this.manualCommand,
    this.context,
    this.helpFormatter,
    this.helpPresentation,
    int? standardInputLimitBytes = 33554432,
  }) : documentedFiles = files,
       standardInputLimitBytes = _validateStandardInputLimit(
         standardInputLimitBytes,
       ),
       _version = requireSemanticVersion(version),
       accessors = accessors ?? const [],
       flags = flags ?? const [],
       options = options ?? const [] {
    _execution = _Execution.create(this);
  }

  late final _Execution _execution;

  /// The application name used in help and completion metadata, not argv paths.
  final String name;

  /// The application's brief help description.
  final String shortDescription;
  final String _version;

  /// Detailed application help and root manual-description prose, or `null`
  /// for no extended description.
  ///
  /// Manual pages interpret lightweight documentation markup in this text;
  /// see [DocumentationSection] for the markup vocabulary.
  final String? longDescription;

  /// Authored exit-status documentation for the application root page.
  final List<DocumentationExitStatus>? exitStatuses;

  /// Authored invocation examples for the application root page.
  final List<DocumentationExample>? examples;

  /// Authored environment-variable documentation propagated from the root.
  final List<DocumentationEnvironmentVariable>? environmentVariables;

  /// Authored file documentation propagated from the root.
  final List<DocumentationFile>? documentedFiles;

  /// Authored cross-references for the application root page.
  final List<DocumentationReference>? seeAlso;

  /// Authored additional sections for the application root page.
  final List<DocumentationSection>? additionalSections;

  /// Non-command manual pages supplied by the application.
  final List<AuthoredManualPage>? authoredPages;

  /// Retained root accessor declarations available at every command scope.
  final List<AccessorListOption> accessors;

  /// Retained explicitly registered global flags; empty by default.
  final List<Flag<Object?>> flags;

  /// Retained root options available at every command scope.
  final List<Option<Object?>> options;

  /// The command path selected when no root child is explicitly named.
  ///
  /// Excludes the application name. Help describes the explicit scope instead.
  final List<String>? defaultCommandPath;

  /// The retained list of application root commands.
  final List<Command> commands;

  /// The optional completion integration installed at the root after [commands].
  final CompletionCommand? completionCommand;

  /// The optional manual integration installed at the root after completion.
  final ManualCommand? manualCommand;

  /// The supplied shared context, or `null` when an internal context is created.
  final MambaContext? context;

  /// The supplied renderer, or `null` to use [MambaHelpFormatter].
  final HelpFormatter? helpFormatter;

  /// Help-only overrides; custom [helpFormatter] instances remain authoritative.
  /// Unset fields use deterministic plain/80 in [fake], terminal policy in [create].
  final HelpPresentation? helpPresentation;

  /// Maximum accepted buffered stdin bytes, defaulting to 32 MiB (33,554,432).
  ///
  /// Must be positive; explicitly pass `null` for unlimited buffering. The same
  /// limit applies to supplied fake input when the processed-input hook is used.
  /// Input is buffered to EOF, not streamed: a producer under the cap that never
  /// closes can still prevent execution from reaching the selected pre-run hook.
  final int? standardInputLimitBytes;

  static int? _validateStandardInputLimit(int? limit) {
    if (limit != null && limit <= 0) {
      throw ArgumentError.value(
        limit,
        'standardInputLimitBytes',
        'must be positive or null (unlimited)',
      );
    }
    return limit;
  }

  /// Creates an adapter returning results instead of delivering process output.
  ///
  /// Mamba does not read stdin, write stdout/stderr, or set the process exit code
  /// through this adapter. Commands and hooks still run: their own file, network,
  /// terminal, and other effects are not captured or mocked.
  ///
  /// Supply [standardInput] to test buffered input in [HookRunner.preRun]. Omission
  /// supplies `null`; an empty byte list is present empty input. Supplied input
  /// obeys [standardInputLimitBytes] at the same pre-run boundary as production.
  /// This adapter shares retained context with other adapters.
  ///
  /// ```dart
  /// final result = await Executor('tool', 'A tool.', '1.0.0', [])
  ///     .fake().execute(['--version']);
  /// switch (result) {
  ///   case MambaSuccessResult(:final output):
  ///     print(output); // tool 1.0.0
  ///   case MambaFailureResult(:final message):
  ///     print(message);
  /// }
  /// ```
  MambaExecutor<MambaExecutionResult> fake({
    ProcessedStandardInput? standardInput,
  }) => _FakeExecutor(
    _execution,
    () async => standardInput,
    helpFormatter ??
        MambaHelpFormatter(
          presentation: HelpPresentation(
            color: helpPresentation?.color ?? false,
            width: helpPresentation?.width ?? 80,
          ),
        ),
  );

  /// Creates a process-facing executor.
  ///
  /// Buffers pipe or regular-file stdin to EOF after persistent setup and before
  /// the selected command's [HookRunner.preRun], obeying [standardInputLimitBytes].
  /// Interactive terminals are ignored. Help/version and commands without that
  /// hook boundary do not read stdin. Overflow is a normal pre-run failure: the
  /// selected pre-run hook, run, and all later post-hooks are skipped.
  ///
  /// This is bounded buffering, not streaming or a backpressure API. A producer
  /// that stays under the cap without closing can still block execution.
  /// Writes returned output unchanged to stdout and recoverable failure messages to
  /// stderr. A failure sets the process exit code; success leaves its existing
  /// value unchanged. This adapter does not terminate the process.
  ///
  /// Call this at the executable entry point. Application-owned effects still
  /// run, and Dart [Error]s are not converted to process failures.
  ///
  /// Default help honors `NO_COLOR` presence and nonterminal stdout, with a
  /// terminal-width/80 fallback. Inject [helpCapabilities] for another terminal
  /// host; explicit [helpPresentation] fields override detected values.
  MambaExecutor<void> create({
    HelpTerminalCapabilities Function()? helpCapabilities,
  }) {
    final process = system_process.SystemMambaProcess(
      standardInputLimitBytes: standardInputLimitBytes,
    );
    return _CreateExecutor(_execution, process, () {
      if (helpFormatter case final formatter?) return formatter;
      final overrides = helpPresentation;
      // Fully explicit settings must work even when capability detection cannot.
      if (overrides?.color != null && overrides?.width != null) {
        return MambaHelpFormatter(presentation: overrides);
      }
      final capabilities = (helpCapabilities ?? _systemHelpCapabilities)();
      final columns = capabilities.stdoutIsTerminal ? capabilities.width : null;
      return MambaHelpFormatter(
        presentation: HelpPresentation(
          color:
              overrides?.color ??
              (capabilities.stdoutIsTerminal &&
                  !capabilities.environment.containsKey('NO_COLOR')),
          width:
              overrides?.width ??
              (columns != null && columns > 0 ? columns : 80),
        ),
      );
    });
  }
}

final class _FakeExecutor implements MambaExecutor<MambaExecutionResult> {
  new(this.execution, this.readStandardInput, this.help);
  final _Execution execution;
  final HelpFormatter help;
  final Future<ProcessedStandardInput?> Function() readStandardInput;
  @override
  Future<MambaExecutionResult> execute(List<String> args) =>
      execution.execute(args, readStandardInput: readStandardInput, help: help);
}

final class _CreateExecutor implements MambaExecutor<void> {
  new(this.execution, this.process, this.help);
  final _Execution execution;
  final system_process.SystemMambaProcess process;
  final HelpFormatter Function() help;

  // Help capability policy is tested through this public adapter with
  // IOOverrides; real byte/status delivery also has process integration tests.
  @override
  Future<void> execute(List<String> args) async {
    final result = await execution.execute(
      args,
      readStandardInput: process.readStandardInput,
      help: help(),
    );
    // Real byte/status delivery is verified through subprocess integration
    // tests; those writes occur outside the parent VM coverage collector.
    // coverage:ignore-start
    for (final warning in result.warnings) {
      process.writeWarning(warning.message);
    }
    switch (result) {
      case MambaSuccessResult(:final output):
        if (output != null) process.writeOutput(output);
      case MambaFailureResult(
        :final output,
        :final error,
        exitCode: final code,
      ):
        if (output != null) process.writeOutput(output);
        process.writeError(error.exception.message);
        process.processExitCode = code;
    }
    // coverage:ignore-end
  }
}

final class _IntegrationCommandAdapter extends Command {
  new(this.integration)
    : super(
        longDescription: integration.longDescription,
        aliases: integration.aliases,
        mandatoryPositionals: integration.mandatoryPositionals,
        discretionaryPositionals: integration.discretionaryPositionals,
        variadic: integration.variadic,
        flags: integration.flags,
        options: integration.options,
      );

  final IntegrationCommand integration;

  @override
  String get name => integration.name;

  @override
  String get shortDescription => integration.shortDescription;

  @override
  FutureOr<String?> run(ValueOf valueOf, List<String> args) =>
      integration.run(valueOf, args);
}

final class _Execution {
  static _Execution create(Executor executor) {
    final commands = <Command>[
      ...executor.commands,
      if (executor.completionCommand case final completion?)
        _IntegrationCommandAdapter(completion),
      if (executor.manualCommand case final manual?)
        _IntegrationCommandAdapter(manual),
    ];
    return _Execution._(
      executor,
      commands,
      CommandRegistry.create(
        executor.name,
        executor.shortDescription,
        longDescription: executor.longDescription,
        version: executor._version,
        exitStatuses: executor.exitStatuses,
        examples: executor.examples,
        environmentVariables: executor.environmentVariables,
        files: executor.documentedFiles,
        seeAlso: executor.seeAlso,
        additionalSections: executor.additionalSections,
        authoredPages: executor.authoredPages,
        flags: executor.flags,
        options: executor.options,
        accessors: executor.accessors,
        commands: commands,
        defaultCommandPath: executor.defaultCommandPath,
      ),
    );
  }

  new _(Executor executor, this.commands, this._registry)
    : _context = executor.context ?? MambaContext(),
      _version = executor._version,
      _standardInputLimitBytes = executor.standardInputLimitBytes {
    _validateGroupDefaults(_registry);
    final record = _registry.toRecord();
    executor.completionCommand?.registryRecord = record;
    executor.manualCommand?.registryRecord = record;
  }
  final MambaContext _context;
  final String _version;
  final int? _standardInputLimitBytes;
  final List<Command> commands;
  final CommandRegistry _registry;
  late final _parser = Parser(_registry);
  Future<MambaExecutionResult> execute(
    List<String> args, {
    required Future<ProcessedStandardInput?> Function() readStandardInput,
    required HelpFormatter help,
  }) async {
    final CommandResolution explicit;
    try {
      explicit = _parser.resolveCommandPath(
        args,
        defaultTarget: _defaultTarget,
      );
    } on Exception catch (error, trace) {
      return _failure(MambaExecutionPhase.parse, error, trace, [
        _registry.name,
      ]);
    }
    final warnings = <MambaAliasWarning>[
      for (final token in explicit.selectedTokens)
        if (token.alias case Alias(deprecated: true))
          MambaAliasWarning(token.spelling, token.commandPath, token.index),
    ];
    final result = await _executeResolved(
      args,
      explicit,
      readStandardInput: readStandardInput,
      help: help,
    );
    if (warnings.isEmpty) return result;
    // Attach once at the invocation boundary, preserving every result's output,
    // failure identity, phase, path, status, and control short-circuit behavior.
    return switch (result) {
      MambaSuccessResult(:final output) => MambaSuccessResult(
        output,
        warnings: warnings,
      ),
      MambaFailureResult(:final exitCode, :final error, :final output) =>
        MambaFailureResult(
          exitCode: exitCode,
          error: error,
          output: output,
          warnings: warnings,
        ),
    };
  }

  Future<MambaExecutionResult> _executeResolved(
    List<String> args,
    CommandResolution explicit, {
    required Future<ProcessedStandardInput?> Function() readStandardInput,
    required HelpFormatter help,
  }) async {
    final helpOrVersion = _requestsControlFlag(args, explicit);
    final selectedPath = helpOrVersion
        ? explicit.path
        : _effectivePath(explicit.path);
    final registry = helpOrVersion
        ? explicit.registry
        : _registry.descendant(selectedPath);
    ParsedArguments parsed;
    try {
      parsed = _parser.parse(
        args,
        defaultPath: selectedPath,
        defaultTarget: _defaultTarget,
      );
    } on Exception catch (error, trace) {
      return _failure(
        MambaExecutionPhase.parse,
        error,
        trace,
        registry.fullPath,
      );
    }
    final path = parsed.$1;
    final errorPath = registry.fullPath;
    if (parsed.version) {
      return MambaSuccessResult(
        parsed.help
            ? '${_registry.name} $_version\n\n${help.format(registry)}'
            : '${_registry.name} $_version',
      );
    }
    final commandPath = _commandsForPath(path);
    final command = commandPath.lastOrNull;
    if (parsed.help || command == null) {
      final helpRegistry = parsed.help ? explicit.registry : registry;
      return MambaSuccessResult(help.format(helpRegistry));
    }
    // Only a group can be left without anything to run, so only a group is
    // handed the formatter and the registry it resolved to.
    if (command is GroupCommand) command.help = CommandHelp(help, registry);
    final valueOf = parsed.$2;
    final readContext = MambaReadContext(_context);
    final persistent = <(PersistentHookRunner, List<String>)>[];
    for (final (index, candidate) in commandPath.indexed) {
      if (candidate is PersistentHookRunner) {
        final hookPath = errorPath.take(index + 2).toList();
        try {
          await candidate.prePersistentRun(valueOf, _context);
          persistent.add((candidate, hookPath));
        } on Exception catch (error, trace) {
          return _failure(
            MambaExecutionPhase.prePersistentRun,
            error,
            trace,
            hookPath,
          );
        }
      }
    }
    if (command is HookRunner) {
      try {
        final input = await readStandardInput();
        final limit = _standardInputLimitBytes;
        if (input != null && limit != null && input.bytes.length > limit) {
          throw MambaException(
            'Standard input exceeds the limit of $limit bytes.',
          );
        }
        await command.preRun(valueOf, readContext, input);
      } on Exception catch (error, trace) {
        return _failure(MambaExecutionPhase.preRun, error, trace, errorPath);
      }
    }
    final String? output;
    try {
      output = await command.run(valueOf, parsed.$3);
    } on Exception catch (error, trace) {
      return _failure(MambaExecutionPhase.run, error, trace, errorPath);
    }
    if (command is HookRunner) {
      try {
        await command.postRun(valueOf, readContext);
      } on Exception catch (error, trace) {
        return _failure(
          MambaExecutionPhase.postRun,
          error,
          trace,
          errorPath,
          output: output,
        );
      }
    }
    try {
      await Future.wait<void>([
        for (final (hook, hookPath) in persistent)
          () async {
            try {
              await hook.postPersistentRun(valueOf, readContext);
            } on Exception catch (error, trace) {
              Error.throwWithStackTrace(
                _error(
                  MambaExecutionPhase.postPersistentRun,
                  error,
                  trace,
                  hookPath,
                ),
                trace,
              );
            }
          }(),
      ], eagerError: true);
    } on MambaExecutionException catch (error) {
      return MambaFailureResult(
        exitCode: error.exception.exitCode,
        error: error,
        output: output,
      );
    }
    return MambaSuccessResult(output);
  }

  MambaFailureResult _failure(
    MambaExecutionPhase phase,
    Object exception,
    StackTrace trace,
    List<String> path, {
    String? output,
  }) {
    final error = _error(phase, exception, trace, path);
    return MambaFailureResult(
      exitCode: error.exception.exitCode,
      error: error,
      output: output,
    );
  }

  MambaExecutionException _error(
    MambaExecutionPhase phase,
    Object exception,
    StackTrace trace,
    List<String> path,
  ) => MambaExecutionException(
    phase: phase,
    exception: exception is MambaException
        ? exception
        : MambaException(exception.toString()),
    stackTrace: trace,
    commandPath: path,
  );
  bool _requestsControlFlag(List<String> args, CommandResolution explicit) {
    for (final (index, token) in args.indexed) {
      if (token == '--') break;
      if (explicit.tokenIndices.contains(index) ||
          explicit.valueTokenIndices.contains(index)) {
        continue;
      }
      if (Parser.isControl(token)) return true;
    }
    return false;
  }

  CommandRegistry _defaultTarget(CommandRegistry scope) =>
      _registry.descendant(_effectivePath(scope.relativePath));

  List<String> _effectivePath(List<String> explicit) {
    final path = [...explicit];
    var followedDefault = false;
    while (true) {
      final scope = _registry.descendant(path);
      final next = scope.defaultCommandPath;
      if (next == null) {
        if (followedDefault &&
            _commandsForPath(path).lastOrNull is GroupCommand) {
          throw MambaRegistryError(
            'Default command path must end at an executable command.',
          );
        }
        return path;
      }
      followedDefault = true;
      path.addAll(scope.canonicalCommandPath(next, allowGroup: true));
    }
  }

  void _validateGroupDefaults(CommandRegistry scope) {
    if (scope.defaultCommandPath != null) _effectivePath(scope.relativePath);
    for (final child in scope.commandRegistries) {
      _validateGroupDefaults(child);
    }
  }

  List<Command> _commandsForPath(List<String> path) {
    var children = commands;
    final selected = <Command>[];
    for (final name in path) {
      final command = children
          .where(
            (candidate) =>
                candidate.name == name ||
                candidate.aliases?.any((alias) => alias.name == name) == true,
          )
          .firstOrNull;
      if (command == null) return const [];
      selected.add(command);
      children = command is GroupCommand ? command.commands : const [];
    }
    return selected;
  }
}
