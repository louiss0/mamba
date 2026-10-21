---
title: Getting Started
description: Scaffold a Dart CLI project with Mamba and add your first command
sidebar:
  order: 1
---

Mamba can scaffold a Dart console package, commands, ordinary classes, and
application-owned services. Use the generated project as a starting point,
then register your commands with an `Executor`.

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

Names passed to `create`, `binary`, `command` (including `--group`), and `test`
become runtime application/command names as well as Dart file names. Use lowercase
letters and digits with single underscores between **letter-led** segments:
`my_app2` is valid; `my__app`, `my_app_`, and `my_2app` are not. Names retain their
exact spelling; the scaffold does not normalize incompatible names. Invalid names
are rejected before setup prompts or filesystem changes. Ordinary class/service
names follow their separate Dart naming rules below.
The command takes a package name and an optional `--description` option,
then creates a directory with that package name:

```sh
cd ~/code
mamba create my_app --description "Manage my application."
# Install dependencies? [Y/n]
# Initialize a Git repository? [y/N]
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
```

The two setup questions default to installing dependencies and declining Git.
`--install` and `--git` answer their respective questions with yes. These flags
are positive-only; omit a flag to answer its question interactively or through
piped input. Negative counterparts are not supported. To select both actions
without prompts:

```sh
mamba create my_app --install --git
```

Closed input fails instead of accepting an Enter default.

If the `mamba` executable is not on your `PATH`, replace
`mamba create my_app --description "Manage my application."` with
`dart pub global run mamba create my_app --description "Manage my application."`.

All answers are collected before the project is written. The command then
runs `dart pub get` only if accepted, always installs `mamba-framework` for
generic agents and Claude, and runs `git init` only if requested. Skill
installation uses
`dart run skills@ get -p mamba --skill mamba-framework --agent generic`
and the equivalent `--agent claude` command. Skills are installed even when
dependencies are declined; setup still runs external commands and is not an
offline mode.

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

This creates `lib/greet.dart` with a typed `Command` class. The action skeleton
declares a required positional `value`, retaining its private handle `_value`.
In `run`, it trims the supplied value, throws
`MambaException('Value must not be blank.')` for empty or whitespace-only input,
and otherwise returns `'Completed greet: $value.'`. Once registered with your
executor, invoke the unmodified scaffold with a value:

```sh
dart run bin/my_app.dart greet "example"
# Completed greet: example.
```

Omitting `value` fails in the parser; supplying an empty or whitespace-only
value reaches `run` and fails there. Edit the description, inputs, and `run`
method to implement your own behavior.

Pass `--group` to scaffold an empty `GroupCommand` for nesting children. It
shows help and does not declare a required `value`:

```sh
mamba command admin --group
```

Pass `--test` to create a matching grouped suite using `Executor.fake()`.
For an action command, it checks help and parser rejection, plus live success
with trimmed output and run-phase validation of empty or whitespace-only values
for the known generated skeleton. Group scaffolds keep generic help and
parser-rejection smoke tests, without an invented required positional:

```sh
mamba command greet --test
mamba command admin --group --test
```

Use `mamba test` when the command already exists. It generates only generic
help/parser smoke tests because it cannot infer custom command behavior:

```sh
mamba test greet
```

Add real behavior tests with valid invocations and assertions about output,
effects, and command-specific failures. When customizing a command generated
with `--test`, update its skeleton-specific behavior tests to match.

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

For a custom greeting example, replace the generated action skeleton with the
following implementation. This version takes no positional value and returns a
fixed greeting; it is not the generated code:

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

Now run the customized greeting command (without the scaffold's `value`):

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

## Scaffold classes and services

Run these commands from the target Dart package root, with a valid
`pubspec.yaml` and package name. They do not search ancestor directories. The
package must declare a Dart language version of **3.13 or newer**; append targets
with older file-level language overrides are rejected without changing their
language markers. These requirements apply to the new commands, not as a new
policy for older scaffolds.

```sh
mamba class <name> [<file>] [--kind <kind>] [--directory <directory>] [--append] [--test]
mamba service <name> [<file>] [--append] [--test]
```

Names must be strict `lower_snake_case`; PascalCase and kebab-case are not
accepted. Multiword names become UpperCamelCase types:

| Command | Type | New source file |
| --- | --- | --- |
| `mamba class auth_token` | `AuthToken` | `lib/src/auth_token.dart` |
| `mamba class http_client` | `HttpClient` | `lib/src/http_client.dart` |
| `mamba service auth` | `AuthService` | `lib/src/services/auth_service.dart` |
| `mamba service auth_service` | `AuthService` | `lib/src/services/auth_service.dart` |

The service suffix is normalized once. In append mode the file positional
controls the filename, but type naming stays the same.

### Kinds and application ownership

`mamba class` defaults to `--kind final` and accepts only these kinds:

| Kind | Declaration |
| --- | --- |
| `plain` | `class` |
| `final` | `final class` |
| `interface` | `interface class` |
| `abstract` | `abstract class` |
| `abstract-interface` | `abstract interface class` |
| `base` | `base class` |
| `sealed` | `sealed class` |

`mamba service` creates one concrete `interface class`: you can instantiate it
or implement a fake in another library, but cannot extend it from another
library. There is no separate abstract contract or implementation file.

Both templates are minimal declarations with an explicit zero-argument `const`
constructor using Dart 3.13 syntax. Abstract and sealed classes remain
non-instantiable. No fields, example dependencies, placeholder operations,
`UnimplementedError`, singleton state, JSON/equality helpers, or Mamba imports
are generated. DTOs, mixins, and arbitrary modifier combinations are out of
scope.

Services are application-owned: pass dependencies through constructors or
focused callbacks. Mamba adds no registration, resolution, or lifecycle
machinery; `MambaContext` remains scalar hook state, not a dependency container.
Imports into consumers, public exports, and wiring are manual. `lib/src/` is an
implementation-library convention, not identifier-level privacy. Neither new
command edits package dependencies or SDK constraints, installs packages, or
generates `part` / `part of` layouts.

### Placement and append

- Classes default to `lib/src/`. `--directory` can choose another subdirectory
  under `lib/`; missing eligible directories are created. `lib/` itself,
  `lib/components/` and its descendants, and `lib/src/services/` and its
  descendants are reserved and rejected, including for append.
- New services go directly in `lib/src/services/`. Service append targets must
  be existing Dart files directly in that directory. There is no directory
  override or nested service destination.
- Destinations resolve relative to the current package root. Paths are checked
  for containment and reserved locations; traversal, absolute paths, alternate
  separators, and symlinks cannot bypass placement rules. Invalid destinations
  are rejected, not silently relocated.
- The file positional and `--append` require one another. Append requires an
  existing eligible `.dart` file; `--directory` cannot accompany append.
  New-file generation rejects existing source or requested test files. There
  is no overwrite/`--force` option or interactive directory picker.

```sh
mamba class auth_token --kind abstract --directory lib/src/auth --test
mamba class session lib/src/auth/auth_token.dart --append --test
mamba service auth --test
mamba service audit lib/src/services/auth_service.dart --append --test
```

### Optional tests

Add `package:test` to the target package yourself before requesting `--test`;
the generators do not add or install it. Suites mirror the owning library:
`lib/src/auth_token.dart` maps to `test/src/auth_token_test.dart`, and
`lib/src/services/auth_service.dart` maps to
`test/src/services/auth_service_test.dart`. Appended declarations share their
library's mirrored suite.

Each declaration gets a named group with an explicitly **skipped behavior-test
placeholder**. Replace it with real behavior tests; it is not a passing
assertion that the type exists and does not instantiate abstract or sealed
types. Existing block-bodied test `main()` functions support structural group
insertion, preserving groups, setup, and tests. Missing standard test/source
imports are added where safe; incompatible imports or unsupported `main()`
shapes are rejected without changing source or tests. Standalone `mamba test`
remains specific to command scaffolds, not generic classes or services.

The new generators prepare and validate source and optional tests together
before writing. Ordinary caught write failures restore existing contents and
remove newly created output files; this is not a crash-safe transaction.

## Syntax checks and formatting

All scaffolds (`create`, `binary`, `command`, `component`, `test`, `class`, and
`service`) use the in-process `analyzer` parser to validate applicable Dart
output before writing. Append checks existing source/test syntax and
conflicting top-level declarations, and uses syntax structure rather than
blind source concatenation or last-brace test insertion. Unsupported or unsafe
append structures, including `part` / `part of` layouts, are rejected without
partially appending output.

These are **syntax-only checks**: no `dart analyze`, analysis server, dependency
resolution, or whole-package compilation guarantee is involved. Run your own
analysis and behavior tests after filling in the scaffolds.

Only `class` and `service` also use the in-process `dart_style` formatter; their
generation paths launch no subprocesses. Existing generators retain their CLI
interfaces, naming, output locations, and formatter behavior,
including `dart format` subprocesses. Parser checks do not automatically supply
application-owned imports or wiring.

Use `mamba class --help` or `mamba service --help` for command options.

## Next steps

- Add typed positionals, flags, and options to your command.
- Use `GroupCommand` for nested commands such as `remote add`.
- Use `Executor.fake()` to test commands without writing to process streams.
- Register `CompletionCommand.preset(createFile: null)` to generate shell
  completions, or extend it for custom generation.
- Use [Clix prompts and components](/guides/prompts/) for interactive input.
