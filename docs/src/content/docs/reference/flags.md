---
title: Flags
description: Make flags in Mamba
---

Flags are named inputs that do not take values. Register them in
`Command.flags` for one command, in `Executor.flags` for the entire command
tree, or in `GroupCommand.propagatedFlags` for the declaring group and all its
descendants. Local declarations apply only when their declaring command is
selected, regardless of token placement. The executor registers no ordinary
flags by default. Every parser recognizes `--help` / `-h` and `--version` / `-v`, without
registering declarations. Read these controls through `ParsedArguments.help`
and `.version`, not `valueOf`. The registry rejects declarations claiming
`--help`, `-h`, `--version`, or `-v`. Help and completion consumers advertise
these controls using `Parser.controlFlags`; registry records contain only
declared inputs. Register `MambaBuiltInFlags.verbose` explicitly to support
`--verbose` / `-V`, and `MambaBuiltInFlags.dryRun` to support `--dry-run`.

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
