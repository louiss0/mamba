---
title: Overview
description: Build a command-line application with Mamba
sidebar:
  order: 2
---

Mamba defines command syntax once and uses those declarations for parsing,
validation, help, completion, and typed value consumption.

## Create an executor

```dart
import 'package:mamba/mamba.dart';

Future<void> main(List<String> args) => Executor(
  'git-like',
  'Manage source changes.',
  '1.0.0',
  [AddCommand()],
).create().execute(args);
```

The version must be semantic. Every parser recognizes help (`--help` / `-h`)
and version (`--version` / `-v`) as intrinsic controls, not registered flags.
The executor registers no ordinary flags by default. Explicitly register
`MambaPreparedFlags.verbose` for `--verbose` / `-V`, or
`MambaPreparedFlags.dryRun` for `--dry-run`; application code defines their behavior.

## Define a command

A command retains the same declaration handles it registers through `super`:

```dart
final class AddCommand extends Command {
  new()
    : super(
        mandatoryPositionals: [path],
        flags: [all],
        options: [message],
      );

  static final path = NormalPositional('path');
  static final all = BooleanFlag(
    'all',
    short: 'a',
    description: 'Add every path.',
  );
  static final message = StringOption.required(
    'message',
    short: 'm',
    regex: RegExp(r'.+'),
    description: 'Commit message.',
  );

  @override
  String get name => 'add';

  @override
  String get shortDescription => 'Add paths to the index.';

  @override
  String run(ValueOf valueOf, List<String> args) {
    final pathValue = valueOf(path);
    final allPaths = valueOf(all);
    final messageValue = valueOf(message);
    return 'Adding ${allPaths ? 'all paths' : pathValue}: $messageValue';
  }
}
```

Run it with:

```sh
dart run <file> add README.md --message "Document Mamba"
```

## Output availability

`valueOf` returns exactly the type described by its declaration:

```dart
final label = StringOption('label');
final String? labelValue = valueOf(label);

final output = StringOption.required('output');
final String outputValue = valueOf(output);

final format = ChoiceOption.withDefault(
  'format',
  choices: OutputFormat.values,
  defaultValue: OutputFormat.text,
);
final OutputFormat formatValue = valueOf(format);
```

Options are optional by default. Positionals are mandatory by default:

```dart
final source = NormalPositional('source');
final destination = NormalPositional.optional('destination');
```

Register `source` in `mandatoryPositionals` and `destination` in
`discretionaryPositionals`; the list types enforce the distinction.

## Groups and accessors

Use `GroupCommand` for nested command paths. Propagated flags and options are
available to the declaring group and its descendants.

Paired options map an all-or-nothing set into one output. Selected options map
the members that were chosen into one output; several members may be chosen
unless the group declares `single: true`. Use each group's `.required`
factory when its output must be present.

Accessor lists group dotted paths such as `--database.host`. Read the value
through the top-level accessor handle; it returns an immutable nested map.

## Trailing arguments

Register a `Variadic` to validate values after `--`. Mamba passes those values
to `run` as `args`; they are deliberately separate from declaration value reads.

## Interactive prompts

Mamba re-exports Trelis, its terminal prompting toolkit, so applications can
ask questions and report progress without a separate dependency. Components
are created through a `StructuralTheme` and resolve to explicit
`PromptResult<T>` outcomes rather than nullable values. The
`mamba component` scaffold generates reusable prompt, selector, picker, and
indicator components. Read the [prompts guide](../prompts/) for usage and
automation boundaries.

## Testing

Use the fake executor to invoke commands without writing to process streams.
Import `package:mamba/executor.dart` for `MambaSuccessResult` and
`MambaFailureResult`, and `package:test/test.dart` for assertions:

```dart
final result = await Executor(
  'tool',
  'Test tool.',
  '1.0.0',
  [AddCommand()],
).fake().execute(['add', 'README.md', '--message', 'Document Mamba']);

expect(result, isA<MambaSuccessResult>());
```
