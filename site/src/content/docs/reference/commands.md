---
title: Commands
description: Define executable and group commands in Mamba
---

Mamba has two command types:

- `Command` represents an executable command.
- `GroupCommand` owns child commands and creates a nested command path.

Both types declare their inputs through the constructor inherited from
`Command`. The executor validates the complete command tree before it handles
an invocation.

## Executable commands

Extend `Command`, provide `name` and `shortDescription`, and implement `run`:

```dart
import 'package:mamba/mamba.dart';

final class CommitCommand extends Command {
  new() : super(mandatoryPositionals: [file], flags: [amend]);

  static final file = NormalPositional(
    'file',
    description: 'File to add to the commit.',
  );
  static const amend = BooleanFlag(
    'amend',
    description: 'Replace the previous commit.',
  );

  @override
  String get name => 'commit';

  @override
  String get shortDescription => 'Record a source change.';

  @override
  String run(ValueOf valueOf, List<String> args) {
    final fileValue = valueOf(file);
    final amendValue = valueOf(amend);
    return amendValue ? 'Amended with $fileValue' : 'Committed $fileValue';
  }
}
```

`run` receives an invocation-bound `ValueOf` function and an immutable list
containing validated values after `--`. It can return `String?` or
`Future<String?>`; a non-null string becomes command output.

The `Command` constructor accepts:

| Parameter | Purpose |
| --- | --- |
| `longDescription` | Detailed help text. |
| `aliases` | Alternative command names. |
| `mandatoryPositionals` | Required positional declarations, in order. |
| `discretionaryPositionals` | Optional or defaulted positionals, in order. |
| `variadic` | Validation for values after `--`. |
| `flags` and `options` | Command-local named inputs. |
| `pairedOptions` | All-or-nothing option groups. |
| `selectedOptions` | Option groups that allow selected members. |
| `accessors` | Dotted option trees. |
| `conflicts` | Pairs of named inputs that cannot be used together. |
| `exitStatuses` and `examples` | Scope-local manual documentation. |
| `environmentVariables` and `files` | Manual documentation propagated to descendants. |
| `seeAlso` and `additionalSections` | Scope-local manual references and authored page sections. |

Manual documentation declaration syntax, validation, and propagation rules are
defined by the [manual documentation reference](./manual-documentation/).

Retain each declaration as a static or instance field and read it through
`valueOf(declaration)`. `ValueOf` is the generic function type
`T Function<T>(ParsedValue<T> input)`: optional declarations return nullable
values, while required and defaulted declarations keep their non-null types.
Reading an unregistered handle raises `StateError`. There is no parsed-input
object or `contains` method; inspect an optional value for null instead.
String lookups are not part of the current API.

## Group commands

A group declares its child list as the first `super` argument:

```dart
final class GitCommand extends GroupCommand {
  new()
    : super(
        [CommitCommand()],
        propagatedFlags: [verbose],
      );

  static const verbose = CountFlag(
    'verbose',
    short: 'V',
    description: 'Increase output verbosity.',
  );

  @override
  String get name => 'git';

  @override
  String get shortDescription => 'Manage source changes.';
}
```

This produces the command path `git commit`. A group's own `flags`, `options`,
positionals, and accessors apply to the group itself. `propagatedFlags` and
`propagatedOptions` apply to the declaring group and every descendant. A
compatible local override preserves kind, output type, and cardinality; retained
ancestor handles read its effective value. Accessor overrides explicitly preserve
every ancestor container and leaf path, and may add local fields.

Propagated flags/options can precede their declaring group's explicit token when
command selection and value consumption have one structural interpretation:
`tool --label=value group run` is valid if `group` propagates `label`.
Separate option values own their tokens even when they spell commands or aliases;
`--label group` cannot also select that group. Unrelated branches can reuse input
names and kinds. If different arities yield multiple structures, Mamba rejects the
invocation before hooks and asks you to name the group first. Content validation
and registration order never choose a route. This lookahead does not expose
unrelated future local inputs, and `--` ends it.

Selecting a group with no child command under it prints that group's help
rather than running anything, because the invocation is a question about the
group's children. The executor hands a selected group the application
`HelpFormatter` and the resolved registry as `GroupCommand.help`, and
`GroupCommand.run` calls `help?.format()`. An ordinary `Command` is never given
it, because a command with inputs to run never needs it. Override `run` on a
group to answer with something else.

`defaultSubCommandPath` names a relative child path selected when no child
is explicitly named at that group. During executor execution, defaults are
resolved before parsing: the selected child receives its own inputs and hooks.
`--help` still describes the explicitly named group, not its default child.
`Executor.defaultCommandPath` is the separate application-level default,
selected when an invocation does not name a child command at the root. A root
without a default renders root help rather than reaching into a group's default.
A command path never begins with the application name.

Calling `GroupCommand.run` or `callChildRun` directly is lower-level: it
forwards an existing reader and trailing list without parsing child inputs or
running the executor lifecycle. Direct `run` follows `defaultSubCommandPath`
when configured; otherwise it formats the injected help.

## Register commands

Pass root commands to `Executor` in declaration order:

```dart
Future<void> main(List<String> args) => Executor(
  'tool',
  'Manage source changes.',
  '1.0.0',
  [GitCommand()],
).create().execute(args);
```

Sibling names and aliases must be unique. Names use a letter-led word form
with optional hyphenated or underscored segments.

## Input conflicts

Use `conflicts` to reject incompatible flags, ordinary options, paired or
selected option members, and accessor leaves:

```dart
final class DeployCommand extends Command {
  new()
    : super(
        flags: [replace],
        options: [output],
        conflicts: {
          'replace': ['output'],
        },
      );

  static const replace = BooleanFlag('replace');
  static final output = StringOption('output');

  @override
  String get name => 'deploy';

  @override
  String get shortDescription => 'Deploy the application.';

  @override
  String run(ValueOf valueOf, List<String> args) => 'Deployed.';
}
```

Accessor leaves use dotted names such as `server.auth.token`. Positional
names, variadics, and accessor group names are not valid conflict entries. A
required input cannot conflict with another input because the other input
would become impossible to supply.


## Command aliases

Declare alternative spellings with `Alias`; aliases remain accepted command
names. Mark aliases being phased out with `deprecated: true`:

```dart
final class DeployCommand extends Command {
  new() : super(aliases: [
    const Alias('publish', deprecated: true),
    const Alias('release'),
  ]);

  @override
  String get name => 'deploy';

  @override
  String get shortDescription => 'Deploy the application.';

  @override
  String run(ValueOf valueOf, List<String> args) => 'Deployed.';
}
```

Default help lists aliases and marks deprecated spellings so existing users can
identify them. Deprecated aliases are not offered as new command-name
completion candidates, but continue to resolve. An explicitly typed deprecated
alias produces a non-fatal warning; canonical names and nondeprecated aliases
remain quiet. Implicit selection through a configured default path does not
produce a warning. See the [command reference](./commands/) for alias declaration details.


For typed numeric positionals, see the [positional reference](./arguments/).
