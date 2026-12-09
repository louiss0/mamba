---
title: Getting Started
description: Build a greeting CLI with Mamba, with or without scaffolding
sidebar:
  order: 1
---

Mamba defines command syntax once and uses those declarations for parsing,
validation, help, completion, and typed value consumption. The `mamba`
scaffolding executable is optional: it can create the starting project and
command files for you, but Mamba applications can also be written by hand.

This tutorial builds a small `greeting` application. Choose your starting
path:

- [Use the optional Mamba scaffolding CLI](#install-the-scaffolding-cli), the
  fastest path and the main tutorial.
- [Start from Dart's own CLI template](#alternative-start-from-darts-cli-template)
  if you do not use Mamba's CLI.

## Install the scaffolding CLI

Mamba requires Dart SDK `^3.13.2`. Install the optional `mamba` executable
globally with Dart:

```sh
dart pub global activate mamba
```

Check that it is available:

```sh
mamba --help
```

If Dart's pub-cache `bin` directory is not on your `PATH`, invoke the same
commands through Dart:

```sh
dart pub global run mamba --help
```

## Create the project

Run `mamba create` from the directory that should contain the new project.
This tutorial uses the positive-only setup flags so creation is deterministic:

```sh
mamba create greeting --install --git
cd greeting
```

`--install` answers yes to dependency installation, and `--git` answers yes to
Git initialization. If either flag is omitted, `create` asks its corresponding
question interactively or through piped input. Enter accepts dependency
installation and declines Git initialization. Negative flag forms are not
supported, and closed input fails rather than accepting a default.

All answers are collected before the project is written. Dependency
installation runs `dart pub get` only when accepted. Skill installation always
runs `dart run skills@ get -p mamba --skill mamba-framework --agent generic`
and the equivalent `--agent claude` command, even when dependency installation
is declined, so setup is not an offline mode. Git initialization runs
`git init` only when accepted.

Because no `--description` is supplied here, the generated package and executor
use the default description `This is a CLI app`. The generated executor uses
version `0.0.0` and starts with no application commands.

Before dependency and skill installation, the scaffold writes:

```text
greeting/
├── bin/
│   └── greeting.dart
├── pubspec.yaml
├── analysis_options.yaml
├── .gitignore
├── AGENTS.md
└── CLAUDE.md
```

Run it once to see the generated application help:

```sh
dart run bin/greeting.dart
```

## Scaffold the first command

From the project root, create a command skeleton:

```sh
mamba command greet
```

This creates `lib/greet.dart`:

```dart
import 'package:mamba/mamba.dart';

final class GreetCommand extends Command {
  new() : super(mandatoryPositionals: [_value]);

  static const _value = NormalPositional(
    'value',
    description: 'Value to process.',
  );

  @override
  String get name => 'greet';

  @override
  String get shortDescription => 'Describe greet.';

  @override
  String run(ValueOf valueOf, List<String> args) {
    final value = valueOf(_value).trim();
    if (value.isEmpty) {
      throw MambaException('Value must not be blank.');
    }
    return 'Completed greet: $value.';
  }
}
```

The scaffold is ordinary Mamba code. `_value` is a private input declaration
retained by the command and registered through `super`. In `run`, `valueOf`
reads that same declaration. The skeleton trims the supplied value, throws
`MambaException` when the trimmed value is empty, and otherwise returns a
success string.

Scaffolding does not register the command in `bin/greeting.dart`; you will do
that after adapting the command.

## Adapt the command

Edit the generated skeleton in three small steps.

First, replace the generic `value` input with a `name` positional and add the
nullable `greeting` option. Register both inputs through `super`:

```diff
-  new() : super(mandatoryPositionals: [_value]);
+  new() : super(
+    mandatoryPositionals: [_name],
+    options: [_greeting],
+  );

-  static const _value = NormalPositional(
-    'value',
-    description: 'Value to process.',
+  static const _name = NormalPositional(
+    'name',
+    description: 'Name to greet.',
   );
+
+  static final _greeting = StringOption(
+    'greeting',
+    description: 'Greeting to use.',
+  );
```

An ordinary `StringOption` is optional, so `valueOf(_greeting)` reads as
`String?`. The application chooses its fallback in `run` rather than encoding
it in the declaration.

Second, update the command description:

```diff
- String get shortDescription => 'Describe greet.';
+ String get shortDescription => 'Greet someone.';
```

Third, replace the example `run` behavior. Keep the trim-and-reject validation,
but make the diagnostic specific to the new input:

```diff
-  final value = valueOf(_value).trim();
-  if (value.isEmpty) {
-    throw MambaException('Value must not be blank.');
-  }
-  return 'Completed greet: $value.';
+  final name = valueOf(_name).trim();
+  if (name.isEmpty) {
+    throw MambaException('Greeting name must not be blank.');
+  }
+  final greeting = valueOf(_greeting) ?? 'Hello';
+  return '$greeting, $name!';
```

The completed command therefore has this contract:

- `name` is mandatory and whitespace-only names are rejected during `run`;
- `--greeting` is optional;
- omitted `--greeting` falls back to `Hello`;
- successful output is exactly `<greeting>, <name>!`.

The completed command is:

```dart
import 'package:mamba/mamba.dart';

final class GreetCommand extends Command {
  new() : super(
    mandatoryPositionals: [_name],
    options: [_greeting],
  );

  static const _name = NormalPositional(
    'name',
    description: 'Name to greet.',
  );

  static final _greeting = StringOption(
    'greeting',
    description: 'Greeting to use.',
  );

  @override
  String get name => 'greet';

  @override
  String get shortDescription => 'Greet someone.';

  @override
  String run(ValueOf valueOf, List<String> args) {
    final name = valueOf(_name).trim();
    if (name.isEmpty) {
      throw MambaException('Greeting name must not be blank.');
    }
    final greeting = valueOf(_greeting) ?? 'Hello';
    return '$greeting, $name!';
  }
}
```

## Register and run the command

Open `bin/greeting.dart` and add `import 'package:greeting/greet.dart';` after
the Mamba import. Then add an instance to the executor's command list:

```dart
Future<void> main(List<String> args) => Executor(
  'greeting',
  'This is a CLI app',
  '0.0.0',
  [GreetCommand()],
).create().execute(args);
```

Run the command with only the positional:

```sh
dart run bin/greeting.dart greet Ada
```

The output is:

```text
Hello, Ada!
```

Supply the optional greeting:

```sh
dart run bin/greeting.dart greet Ada --greeting Welcome
```

The output is:

```text
Welcome, Ada!
```

Supplying whitespace as the name reaches `run` and fails with
`MambaException('Greeting name must not be blank.')`. Omitting `name` is a
parse failure, so `run` is not called.

## Make it the default command

Pass the command path as `defaultCommandPath`:

```dart
Future<void> main(List<String> args) => Executor(
  'greeting',
  'This is a CLI app',
  '0.0.0',
  [GreetCommand()],
  defaultCommandPath: ['greet'],
).create().execute(args);
```

The default applies when no child command is explicitly named. Positional input
can still reach that default command, so both of these invocations succeed:

```sh
dart run bin/greeting.dart greet Ada
dart run bin/greeting.dart Ada
```

Both print:

```text
Hello, Ada!
```

Running the executable with no arguments also selects `greet`, but that
invocation cannot satisfy the mandatory `name` positional:

```sh
dart run bin/greeting.dart
```

Execution therefore fails during parsing before `run` is called. This example
shows an important distinction: selecting a default command does not relax the
selected command's input requirements.

## Alternative: start from Dart's CLI template

If you do not install Mamba's scaffolding executable, start with Dart's own CLI
template instead. Use a fresh parent directory; do not run this inside the
scaffolded project created above:

```sh
dart create -t cli greeting
cd greeting
dart pub add mamba
```

The template initially uses `package:args`. Its pieces map onto Mamba as
follows:

| Dart CLI template | Mamba replacement |
| --- | --- |
| `buildParser()` and `ArgParser` declarations | input declarations retained by a `Command` and registered through `super` |
| `results.rest` | typed positional reads through `ValueOf` |
| hand-written help and version flags | Mamba's intrinsic `--help` / `-h` and `--version` / `-v` controls |
| `printUsage` | help generated from the command registry |
| manual parse-error handling in `main` | parser failures reported through `Executor` |

Create `lib/greet.dart` with the same final `GreetCommand` written in the
tutorial above. Replace the template's `bin/greeting.dart` with the same Mamba
executor registration, keeping version `0.0.0` so the two paths converge.
Replacing the file removes the `args` import, `buildParser()`, `printUsage()`,
and manual parse loop. Then remove the now-unused parsing dependency:

```sh
dart pub remove args
```

The manual and scaffolded paths now have the same Mamba command, executor
registration, and runtime behavior. The Mamba scaffolding executable remains
an optional generator, not a runtime requirement.

## Next steps

- Learn how to verify command behavior in the [testing guide](/guides/testing/).
