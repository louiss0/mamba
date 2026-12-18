---
title: Executor
description: Configure and run a Mamba command tree
---

`Executor` is the composition root for a Mamba application. It validates the
command tree, parses each argument list, runs hooks and the selected command,
and delivers the resulting output or failure.

Its four required arguments are the application name, short description,
semantic version, and root command list.

## Production execution

Call `create()` to connect execution to the current process:

```dart
import 'package:mamba/mamba.dart';

Future<void> main(List<String> args) => Executor(
  'my-cli',
  'Manage application resources.',
  '1.0.0',
  [DeployCommand(), StatusCommand()],
).create().execute(args);
```

The production executor reads piped standard input from the current process,
forwards non-null command output unchanged to stdout, and writes nothing when
the command returns `null`. A successful execution leaves the process exit
code untouched. On failure, the executor writes the single error message to
stderr and assigns its exit code to the process. If `run` succeeded before a
post-hook failed, that retained output is still delivered to stdout.

```mermaid
flowchart TD
    A["Receive command-line arguments"] --> B["Resolve the selected registry<br/>and its default path"]
    B --> C["Parse the command path and typed inputs"]
    C --> D{"Framework output or command?"}

    D -->|Help or version| E["Prepare framework output"]
    D -->|Command| F["Run persistent pre-hooks<br/>from outer group to inner group"]
    F --> G{"Does the command use hooks?"}
    G -->|Yes| H["Read standard input<br/>and run the command pre-hook"]
    G -->|No| I["Run the selected command"]
    H --> I
    I --> J["Run the command post-hook<br/>after successful setup and run"]
    J --> K["Run persistent post-hooks concurrently<br/>until success or first failure"]

    C -. "Parse failure" .-> M
    F -. "Hook failure" .-> L["Record the phased failure"]
    H -. "Hook failure" .-> L
    I -. "Command failure" .-> L
    J -. "Post-hook failure" .-> L
    L --> M
    K -. "First observed post-hook failure" .-> M

    E --> M{"Execution result"}
    K --> M
    M -->|Success| N["Write non-null output to standard output"]
    M -->|Failure| O["Write the error to standard error<br/>and set its exit code"]
```

### Automatic help presentation

The default help renderer uses plain output when stdout is not a terminal or
`NO_COLOR` is present, otherwise color. It uses a positive terminal column count
or falls back to 80. `helpPresentation` overrides either field independently;
for example `HelpPresentation(color: false, width: 72)`. A custom `helpFormatter`
is authoritative and is not automatically restyled or rewrapped.

Terminal hosts and tests may inject a capability resolver through
`create(helpCapabilities: resolver)`, returning `HelpTerminalCapabilities`.
The resolver runs for each invocation unless the formatter or both overrides
make detection unnecessary. This configures help, not general terminal widgets
or failure diagnostics. See [help presentation](../../guides/help-formatter/).

## Test execution

Call `fake()` to receive a result without process I/O. Supply
`standardInput` when the selected command reads input in `HookRunner.preRun`:

```dart
final input = ProcessedStandardInput(utf8.encode('{"enabled":true}'));
final result = await Executor(
  'my-cli',
  'Manage application resources.',
  '1.0.0',
  [ImportCommand()],
).fake(standardInput: input).execute(['import']);

switch (result) {
  case MambaSuccessResult(:final output):
    print(output);
  case MambaFailureResult(:final exitCode, :final error):
    print('Failed with $exitCode: ${error.exception.message}');
}
```

Import `package:mamba/executor.dart` for result and phase types, and
`package:mamba/processed_standard_input.dart` for `ProcessedStandardInput`.
Import `dart:convert` when using `utf8.encode`. Omitting `standardInput`
supplies `null` to the selected command's pre-hook. Default help from `fake()`
is deterministic plain output at 80 columns; `helpPresentation` can override it
without consulting the host terminal or environment.

`fake()` does not answer, intercept, or suppress Trelis prompts or other
terminal effects a command performs. Inject a `StructuralTheme` or an
application-owned prompt service to test interactive behavior; see
[testing prompts and progress](../../guides/testing/#test-prompts-and-progress).

`MambaSuccessResult.output` is nullable because commands may intentionally
produce no output. `MambaFailureResult` exposes `exitCode`, output produced
before a post-hook failed, and one required `error`. This `MambaExecutionException`
records its phase, exception, stack trace, and command path, including the
application name. Persistent hook failures identify the owning group;
ordinary hook and run failures identify the selected command. The `message`
getter returns `error.exception.message`.

```mermaid
flowchart TD
    A["Receive test arguments"] --> B["Resolve and parse the invocation"]
    B --> C{"Framework output or command?"}
    C -->|Help or version| D["Create a success result<br/>with framework output"]
    C -->|Command| E["Run persistent and command pre-hooks"]
    E --> F["Run the selected command"]
    F --> G["Run command post-hook, then<br/>await success or first failure<br/>of concurrent persistent post-hooks"]
    G --> H["Create a success result<br/>with nullable command output"]

    B -. "Parse failure" .-> I["Record phase, exception,<br/>stack trace, and command path"]
    E -. "Hook failure" .-> I
    F -. "Command failure" .-> I
    G -. "Cleanup failure" .-> I
    I --> J["Create a failure result<br/>with exit code, output, and one error"]

    D --> K["Return MambaExecutionResult"]
    H --> K
    J --> K
```

## Execution lifecycle

For a normal command invocation, Mamba performs these steps:

1. Resolve and parse the command path and inputs.
2. Run persistent pre-hooks from the outermost selected group inward.
3. Read standard input and run the selected command's pre-hook, when present.
4. Run the selected command.
5. Run its post-hook after all pre-hooks and `run` completed successfully.
6. After `postRun` succeeds, run persistent post-hooks concurrently and await
   either the whole batch's success or its first observed failure.
7. Return the success or failure result.

Persistent pre-hooks and ordinary command phases run sequentially. Any failure
stops later phases: pre-hook and `run` failures skip every post-hook, and a
`postRun` failure skips the persistent post-hook batch. Persistent post-hooks
run concurrently; already-started hooks cannot be cancelled automatically.
The executor uses `Future.wait` with `eagerError: true`: success waits for all
hooks, but the first observed failure completes the invocation immediately.
An `Exception` produces a failure result; a Dart `Error` escapes. Siblings keep
running and may produce effects after execution returns. Later batch failures
are consumed, not exposed, and do not replace the first observed failure.

Help and version are control paths. They return framework output without
running command behavior or requiring the command's ordinary inputs.

## Built-in flags

Help (`--help` / `-h`) and version (`--version` / `-v`) are intrinsic parser
controls at every command scope, not registered flags. The executor registers
no ordinary flags by default.

## Prepared flags

To support `--verbose` / `-V`, add `MambaPreparedFlags.verbose` to the executor's
`flags` list, then read that same declaration through `valueOf`. To support
`--dry-run`, register `MambaPreparedFlags.dryRun` likewise. Command-local and
propagated registrations are also supported. Application behavior decides
what these ordinary flags mean.

## Configuration

Optional named parameters configure the root command surface:

| Parameter | Purpose |
| --- | --- |
| `longDescription` | Detailed root help text. |
| `flags` | Flags available throughout the command tree. |
| `options` | Options available throughout the command tree. |
| `accessors` | Root dotted accessor trees available to every command. |
| `defaultCommandPath` | Root command path selected when the invocation does not name a child at the root. |
| `completionCommand` | Optional completion integration installed as a root command after application commands. |
| `manualCommand` | Optional manual-generation integration installed as a root command after completion. |
| `context` | Executor-scoped hook state. |
| `helpFormatter` | Custom help rendering policy; authoritative over presentation overrides. |
| `helpPresentation` | Explicit help color and/or positive prose width; unset fields use adapter defaults. |
| `standardInputLimitBytes` | Maximum buffered stdin size in bytes (default 33,554,432); positive integer or `null` for unlimited. |

The version must satisfy Mamba's Semantic Version 2.0.0-shaped validation,
for example `1.2.3` or `1.2.3-rc.1`.

```dart
final configuration = AccessorListOption('config', [
  AccessorStringOption.required('host'),
]);

final class DeployCommand extends Command {
  
  
  @override
  String get name => 'deploy';

  @override
  String get shortDescription => 'Deploy the application.';

  @override
  String run(ValueOf valueOf, List<String> args) {
    final values = valueOf(configuration);
    return 'Deploying to ${values['host']}';
  }
}

final executor = Executor(
  'my-cli',
  'Manage application resources.',
  '1.0.0',
  [DeployCommand()],
  accessors: [configuration],
);
```

The accessor may appear before or after the command token, for example
`my-cli --config.host localhost deploy` or
`my-cli deploy --config.host localhost`.

## Executor-owned integrations

`completionCommand` and `manualCommand` are nullable integration properties.
A `null` property means that integration is absent; no command names are
reserved for it.

Supplied integration objects are not ordinary `Command` instances. They cannot
be placed in `commands`, nested in a `GroupCommand`, or supplied through any
other command-tree position. Supply them only through these properties.

After validating the configured application commands, the executor privately
installs each supplied integration as a canonical root command. Application
commands retain their configured order; completion is appended next and manual
generation last. Ordinary root collision validation then applies to the
effective command surface. An application command may use the name `completion`
or `manual` only when the corresponding integration is absent or a subclass
selects a different name.

The default canonical invocation paths are:

| Property | Default path | Artifact machinery |
| --- | --- | --- |
| `completionCommand` | `completion` | [Completion generation](/reference/completion-generation/) |
| `manualCommand` | `manual` | [Manual generation](/reference/manual-generation/) |

Integration input contracts are fixed. `CompletionCommand` owns its shell,
path, and force declarations; `ManualCommand` owns its output-root, format, and force
declarations. Subclasses may customize metadata and execution behavior, but
constructor parameters do not replace those input declarations.

After whole-tree validation, the executor assigns the complete root registry
record to each supplied integration before it can run. Reusing one integration
object across configured executors replaces that mutable record; the latest
assignment wins. Use fresh instances when independent metadata is required.

Default command paths may select integration command paths. Hooks are not
supported for integrations: integration commands do not participate in
`HookRunner` or `PersistentHookRunner` lifecycle behavior. Otherwise parsing,
help, aliases, default resolution, errors, and adapter delivery follow the same
invocation model as ordinary commands.

## Default commands

`defaultCommandPath` is a list of command names relative to the application
root:

```dart
final executor = Executor(
  'my-cli',
  'Manage application resources.',
  '1.0.0',
  [StatusCommand()],
  defaultCommandPath: ['status'],
);
```

The default applies when no child command is explicitly named at that scope,
even when flags or options are supplied. A group's `defaultSubCommandPath`
applies once that group has been selected; a root without a default renders
root help rather than implicitly selecting a group's default. Default chains
are resolved before parsing the selected command. Help describes the explicit
scope, not its implicit default.

## Configuration and reuse

Construction validates every descendant and default path. Ordinary command
instances may be shared across configured executors and registered at multiple
paths within a tree. Normal declaration rules still apply, including valid names
and unambiguous sibling spellings; instance identity adds no restriction.
Completion and manual integrations follow the separate executor-owned placement
rules defined above.

Shared ordinary command instances also share mutable command state and
framework-injected metadata. Shared integration objects likewise share their
mutable registry record. Group help is assigned for the selected placement
during execution. Use fresh command instances when independent state and
metadata are required.

One configured `Executor` may create multiple fake/process adapters. All share
one retained scalar hook context; an injected context preserves its identity.
Overlapping and reentrant calls are allowed, including through different
adapters. Each invocation awaits its own persistent post-hook batch until
success or the first observed failure.
Command instances and context remain shared, so applications must coordinate
mutable state and effects. Use separate configured executors with fresh
command instances and contexts when invocations need isolated state.

Fake execution does not intercept application-owned effects or their mocks.
Nonzero statuses remain exception-driven. Execution catches `Exception`, not
`Error`: Errors escape without a guarantee of remaining post-hooks. Post-hooks
run only after successful setup and `run`, not as failure cleanup. Applications
must handle their own resource cleanup on failed setup or execution.


### Deprecated-alias warnings

Fake execution keeps diagnostics separate from output and failures. Both
`MambaSuccessResult` and `MambaFailureResult` expose an immutable `warnings`
list of `MambaAliasWarning` values. Each warning provides `alias`, the canonical
`commandPath` (including the application name), the original `tokenIndex`, and
its standard `message`. Warnings do not change success, failure status, output,
or control-path behavior. Production execution writes warnings to stderr; they
do not contaminate stdout. See the [command reference](./commands/) for alias declaration details.

### Bounded buffered standard input

`standardInputLimitBytes` defaults to 32 MiB (33,554,432 bytes). Set a larger
positive value to raise the bound, or explicitly pass `null` for unlimited
buffering. This policy applies to ordinary noninteractive stdin and fake input
supplied to `Executor.fake(standardInput: ...)`. Input is buffered completely,
not streamed; an under-limit producer that never closes can still block
execution. Overflow is a pre-run failure rather than truncation: the selected
command's `preRun`, `run`, and post-hooks do not run. Configuration rejects
zero and negative limits. See the [executor reference](./executor/) and [hook lifecycle reference](./hooks/).
