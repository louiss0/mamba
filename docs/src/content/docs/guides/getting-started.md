---
title: Getting Started
description: Scaffold a Dart CLI project with Mamba and add your first command
sidebar:
  order: 1
---

Mamba can scaffold a Dart console package and generate command skeletons for
it. You can use the generated project as a starting point, then register your
commands with an `Executor`.

## Install the Mamba CLI

Mamba requires Dart SDK `^3.13.2` and uses Dart 3.13 constructor syntax in its
source and examples. Install the `mamba` executable globally with Dart:

```sh
dart pub global activate mamba
```

This installs the `mamba` command. If Dart's pub-cache `bin` directory is not
on your `PATH`, run the same commands through Dart instead:

```sh
dart pub global run mamba --help
```

Check that the CLI is available:

```sh
mamba --help
```

## Create a project

Run `mamba create` from the directory that should contain your new project.
The command takes a package name and an optional `--description` option,
then creates a directory with that package name:

```sh
cd ~/code
mamba create my_app --description "Manage my application."
# Install dependencies? [Y/n]
# Initialize a Git repository? [y/N]
# Install the cli-maker design skill? [y/N]
cd my_app
```

The package name must start with a lowercase letter and may contain lowercase
letters, numbers, and underscores. For example, `my_app` is valid, while
`MyApp` is not.

The `--description` option is optional. When it is left off, the description
defaults to `This is a CLI app`; there is no description prompt:

```sh
cd ~/code
mamba create my_app
# Install dependencies? [Y/n]
# Initialize a Git repository? [y/N]
# Install the cli-maker design skill? [y/N]
```

The three setup questions default to installing dependencies, declining Git,
and declining the optional CLI-design skill. `--install` and `--git` answer
their respective questions with yes. `--cli-maker` accepts the optional skill;
`--no-cli-maker` declines it. Those two flags conflict. Answer every step to
avoid prompts, for example:

```sh
mamba create my_app --install --git --no-cli-maker
```

Closed input fails instead of accepting an Enter default.

If the `mamba` executable is not on your `PATH`, replace
`mamba create my_app --description "Manage my application."` with
`dart pub global run mamba create my_app --description "Manage my application."`.

All answers are collected before the project is written. The command then
runs `dart pub get` only if accepted, installs `mamba-framework` for generic
agents and Claude, and runs `git init` only if requested. Skill installation
uses `dart run skills@ get -p mamba --skill mamba-framework --agent generic`
and the equivalent `--agent claude` command, adding `--skill mamba-cli-maker`
only when selected. Skills are installed even when dependencies are declined;
setup still runs external commands and is not an offline mode.

The generated project initially contains:

```text
my_app/
├── bin/
│   └── my_app.dart
├── pubspec.yaml
├── analysis_options.yaml
├── .gitignore
├── AGENTS.md
└── CLAUDE.md
```

Its `pubspec.yaml` records your supplied or default description and targets Dart
`^3.13.2`, matching Mamba's language version.

The generated executable uses Mamba's `Executor` at version `0.0.0` and starts
with no application commands. Run it to see the generated help output:

```sh
dart run bin/my_app.dart
```

Run the create command from the parent directory, not after entering
`my_app`.

## Scaffold a command

From the root of the generated project, create a command skeleton with
`mamba command`:

```sh
mamba command greet
```

This creates `lib/greet.dart` with a typed `Command` class. The generated
command is intentionally small: edit its description and `run` method to
implement your behavior.

Pass `--group` to scaffold an empty `GroupCommand` for nesting children:

```sh
mamba command admin --group
```

Pass `--test` to create a matching grouped test suite that checks help and
rejection of an undeclared input through `Executor.fake()`. Add a valid
invocation to test actual command behavior:

```sh
mamba command greet --test
mamba command admin --group --test
```

Use `mamba test` when the command already exists:

```sh
mamba test greet
```

Both scaffolders support appending related declarations to mirrored files.
For example, these commands append `UserCommand` to `lib/admin.dart` and its
suite to `test/admin_test.dart`:

```sh
mamba command user lib/admin.dart --append --test
mamba test role lib/admin.dart --append
```

Create another process-facing entry point with an empty executor by running:

```sh
mamba binary worker
```

This creates `bin/worker.dart` with a call to `Executor.create()`.

For example, update the generated file to:

```dart
import 'package:mamba/mamba.dart';

final class GreetCommand extends Command {
  @override
  String get name => 'greet';

  @override
  String get shortDescription => 'Greet the user.';

  @override
  String run(ValueOf valueOf, List<String> args) =>
      'Hello from Mamba!';
}
```

Use `mamba command --help` to see the command-scaffolding options. You can
also use the equivalent Dart invocation when the global executable is not on
your `PATH`:

```sh
dart pub global run mamba command greet
```

## Register the command

Scaffolding creates the command file, but it does not modify your executable's
command list. Import the command in `bin/my_app.dart` and register an instance
with the executor:

```dart
import 'package:mamba/mamba.dart';
import '../lib/greet.dart';

Future<void> main(List<String> args) => Executor(
  'my_app',
  'A command-line application.',
  '0.0.0',
  [GreetCommand()],
).create().execute(args);
```

Now run the command:

```sh
dart run bin/my_app.dart greet
```

The output is:

```text
Hello from Mamba!
```

Mamba generates help from the same command definitions used for parsing and
execution. View it with:

```sh
dart run bin/my_app.dart --help
```

You should see `greet` listed under `Commands`. Use the command-specific help
while developing it:

```sh
dart run bin/my_app.dart greet --help
```

## Choose a default command

If one command should run when no command name is supplied, pass its path as
`defaultCommandPath`:

```dart
Future<void> main(List<String> args) => Executor(
  'my_app',
  'A command-line application.',
  '0.0.0',
  [GreetCommand()],
  defaultCommandPath: ['greet'],
).create().execute(args);
```

With this setting, running `dart run bin/my_app.dart` executes `greet`. An
explicit command name, such as `dart run bin/my_app.dart greet`, still selects
the command directly.

## Next steps

- Add typed positionals, flags, and options to your command.
- Use `GroupCommand` for nested commands such as `remote add`.
- Use `Executor.fake()` to test commands without writing to process streams.
- Register `CompletionCommand.preset(createFile: null)` to generate shell
  completions, or extend it for custom generation.
- Use [Clix prompts and components](/guides/prompts/) for interactive input.
