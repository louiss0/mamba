---
title: Flags
description: Make flags in Mamba
---

Flags are named inputs that do not take values. Register them in
`Command.flags` for one command, in `Executor.flags` for the entire command
tree, or in `GroupCommand.propagatedFlags` for the declaring group and all its
descendants. Local declarations apply only when their declaring command is
selected, regardless of token placement. The executor registers no ordinary
flags by default. See [Prepared flags](#prepared-flags) for Mamba's reusable
verbosity and dry-run declarations, and [Built-in flags](#built-in-flags)
for the automatic `--help` / `-h` and `--version` / `-v` paths.

The examples below show help without its ANSI colors.

## `BooleanFlag`

`BooleanFlag` is a concrete `Flag` that parses whether a named switch is on or
off. It accepts `--name`, an optional one-letter `-n` alias, and its short alias
inside a bundle such as `-fn`. `defaultValue` is returned when the flag is
omitted and defaults to `false`. Setting `negatable: true` also registers
`--no-name`, which sets the parsed value to `false`.

Use `description` to explain the flag in help. Set `hidden: true` to keep all of
its spellings parseable while omitting it from the default help formatter.

:::note[The command receives]

For a retained `force` declaration, both of these
invocations produce a boolean value:

```console
mamba deploy --force
mamba deploy --no-force
```

The command reads that value through the retained declaration:

```dart
@override
FutureOr<String?> run(
  ValueOf valueOf,
  List<String> args,
) {
  final forceValue = valueOf(force);
  return 'force: $forceValue';
}
```

`--force` and `-f` produce `true`; `--no-force` produces `false`. When the flag
is omitted, `valueOf(force)` returns `defaultValue`.

:::

:::note[The help formatter shows]

With `short: 'f'` and `description: 'Replace the existing deployment.'`, the
Flags section contains:

```text
[ -f|--force|--no-force ] Replace the existing deployment.
```

The example above is the formatter's current output for a negatable flag:
every spelling the parser accepts appears in the entry, and no separate line
reports the default. `test/help_formatter_test.dart` asserts this rendering,
so the example cannot drift from it.

Without a short alias, the entry starts with `--force` and reads
`[ --force ] Replace the existing deployment.`. A negatable flag lists its
`--no-force` spelling in the same entry; `defaultValue` never adds a separate
entry. Setting `hidden: true` removes the entry from help without disabling
parsing.

:::

## `CountFlag`

`CountFlag` is a concrete `Flag` that counts how many times its spelling is
supplied. It accepts `--name`, an optional one-letter alias, repeated long or
short spellings, and repeated short aliases in a bundle. An omitted count flag
has the value `0`.

Register it through `Command.flags`, `Executor.flags`, or
`GroupCommand.propagatedFlags`. Its `description`, `short`, and `hidden`
configuration have the same help behavior as a boolean flag.

:::note[The command receives]

For a retained `verbose` declaration, these invocations each produce a count
of `2`:

```console
mamba build -VV
mamba build --verbose --verbose
```

The command reads the integer through the retained declaration:

```dart
@override
FutureOr<String?> run(
  ValueOf valueOf,
  List<String> args,
) {
  final verbosity = valueOf(verbose);
  return 'verbosity: $verbosity';
}
```

`valueOf(verbose)` returns `0` when the flag is omitted.

:::

:::note[The help formatter shows]

With `description: 'Increase output verbosity.'`, the Flags section contains:

```text
[ -V|--verbose ] Increase output verbosity.
```

The formatter does not add a repetition marker: `-VV`, repeated `-V`, and
repeated `--verbose` are parser spellings rather than separate help forms.
Without `short`, the entry starts with `--verbose`; with `hidden: true`, the
entry is omitted.

:::

## Prepared flags

`MambaPreparedFlags` supplies reusable ordinary declarations and is exported
from `package:mamba/mamba.dart`:

| Declaration | Type | Spellings | Value when omitted |
| --- | --- | --- | --- |
| `MambaPreparedFlags.verbose` | `CountFlag` | `--verbose`, `-V` | `0` |
| `MambaPreparedFlags.dryRun` | `BooleanFlag` | `--dry-run` | `false` |

Both are **opt-in**. Register them in `Executor.flags` to make them global,
`Command.flags` for one command, or `GroupCommand.propagatedFlags` for the
declaring group and its descendants. Read the same registered declarations
through `valueOf`; reading an unregistered handle raises `StateError`.

Mamba does not automatically enable logging, print extra diagnostics, or
suppress effects when these flags are supplied. Application code implements
that behavior. The prepared dry-run flag has no short alias and is not
negatable, so it does not accept `--no-dry-run`.

For example, register both globally and use their values in a command:

```dart
import 'package:mamba/mamba.dart';

final class PublishCommand extends Command {
  @override
  String get name => 'publish';

  @override
  String get shortDescription => 'Publish the application.';

  @override
  String run(ValueOf valueOf, List<String> args) {
    final dryRun = valueOf(MambaPreparedFlags.dryRun);
    final verbosity = valueOf(MambaPreparedFlags.verbose);
    // Real publishing effects would also need to respect dryRun here.
    final action = dryRun ? 'Would publish' : 'Publish';
    return '$action (verbosity: $verbosity).';
  }
}

final executor = Executor(
  'my-cli',
  'Manage application releases.',
  '1.0.0',
  [PublishCommand()],
  flags: [MambaPreparedFlags.verbose, MambaPreparedFlags.dryRun],
);

Future<void> main(List<String> args) => executor.create().execute(args);
```

```console
my-cli publish
# Publish (verbosity: 0).
my-cli publish --dry-run -VV
# Would publish (verbosity: 2).
my-cli publish --verbose --verbose
# Publish (verbosity: 2).
```

Use uppercase `-V` for verbosity: lowercase `-v` requests built-in version output.
Without registering the verbosity declaration, `--verbose` and `-V` are
rejected rather than implicitly enabling it.

## Built-in flags

Help and version look like flags in help output, but are intrinsic parser
controls, not declared flags:

| Control | Spellings | Executor behavior |
| --- | --- | --- |
| Help | `--help`, `-h` | Render help for the explicitly selected command scope. |
| Version | `--version`, `-v` | Print the application name and version supplied to `Executor`. |

Every parser recognizes them without registration, including inside valid
short bundles. The executor answers these requests without running command
behavior or hooks, or requiring its ordinary inputs. Help and version may be
requested together.

The registry reserves the names `help` and `version` and short aliases `h` and
`v`; application declarations cannot claim them. There are no
`MambaPreparedFlags.help` or `.version` handles to register, and built-in help/version controls are not declarations.

For low-level parsing, import `package:mamba/parser.dart` and inspect
`ParsedArguments.help` and `.version`, not `valueOf`. Help and completion
consumers advertise the controls using `Parser.controlFlags`; registry records
contain only declared inputs.

Control bypass is order-sensitive: an error before a recognized request still
fails, while later ordinary tokens are ignored. Entire short bundles are
validated, so `-hx` still fails when `x` is unknown. Tokens after `--`, and
control-looking text owned by an option value, are not control requests.
