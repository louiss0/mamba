# Mamba

Mamba is a declarative Dart framework for building command-line applications. It
lets Dart developers define commands and their inputs once, then uses those
definitions for parsing, validation, help output, execution, testing, and shell
completion. Mamba exists to remove the drift and repetitive glue between a
CLI's syntax and the code that implements it.

[![pub package](https://img.shields.io/pub/v/mamba.svg)](https://pub.dev/packages/mamba)
[![downloads](https://img.shields.io/pub/dm/mamba.svg)](https://pub.dev/packages/mamba)
[![license](https://img.shields.io/github/license/louiss0/mamba.svg)](https://github.com/louiss0/mamba/blob/main/LICENSE)
[![release workflow](https://github.com/louiss0/mamba/actions/workflows/publish.yml/badge.svg)](https://github.com/louiss0/mamba/actions/workflows/publish.yml)

![Mamba logo](https://raw.githubusercontent.com/louiss0/mamba/main/assets/Mamba-CLI.png)

[Read the full documentation](https://mamba-docs.onrender.com/)

## Features

- Define commands as Dart classes with typed, validated inputs.
- Support nested commands through `GroupCommand`.
- Handle positionals, variadic arguments, boolean and count flags, typed
  options, repeatable options, paired options, and dotted accessors.
- Generate help from the same command definitions used by the parser.
- Add lifecycle hooks and typed executor-scoped context.
- Test invocations without writing to process streams through `Executor.fake()`.
- Generate Bash, Zsh, Fish, PowerShell, and Carapace completions.
- Scaffold Dart CLI projects, executables, commands, classes, services, and tests
  with `mamba`.
- Build interactive prompts and progress indicators with the re-exported Clix
  toolkit and Mamba's line-based component adapters.

## Installation

Mamba requires Dart SDK `^3.13.2`.

Mamba uses Dart 3.13 primary constructors where appropriate and concise
in-body constructor declarations throughout its source and examples.
Constructors declared inside a class use `new` or `factory` without repeating
the class name.

Add it to an existing Dart package:

```sh
dart pub add mamba
```

To install the optional project and command scaffolding executable globally:

```sh
dart pub global activate mamba
```

## Scaffold a project

The global executable can create a Dart console package and add command
skeletons:

```sh
mamba create my_app --description "Manage my application."
# Install dependencies? [Y/n]
# Initialize a Git repository? [y/N]
cd my_app
dart run bin/my_app.dart
mamba command greet
mamba command admin --group
mamba binary worker
mamba command status --test
```

`mamba create` asks about dependency installation (Enter means yes) and Git
initialization (Enter means no), in that order, before creating the project.
`--install` and `--git` answer their respective questions with yes. Both flags
are positive-only: omit a flag to answer its question interactively (or through
piped input); negative flags are not supported. For setup without prompts,
select both actions with `mamba create my_app --install --git`.

After collecting the answers, it writes the project, runs `dart pub get` only
if installation was accepted, always installs `mamba-framework` for generic
agents and Claude, and runs `git init` only if requested. Skill installation uses
`dart run skills@ get -p mamba --skill mamba-framework --agent generic` and
the equivalent `--agent claude` command. Skills are installed even if dependency
installation is declined; this is not an offline mode. Closed setup input fails
rather than accepting defaults. Set the optional `--description` option to provide a short
description; if omitted, it defaults to `This is a CLI app` without prompting.
The generated command file still needs to be registered in the
application's command list. An action scaffold such as `mamba command greet`
declares a required positional `value` and retains its private handle `_value`.
Its `run` method trims the supplied value, throws
`MambaException('Value must not be blank.')` for empty or whitespace-only input,
and otherwise returns `'Completed greet: $value.'`. Once registered, run it with
`dart run bin/my_app.dart greet "example"` to get `Completed greet: example.`.
Omitting `value` is a parser failure; a supplied blank value fails during `run`.
`--group` instead generates an empty `GroupCommand` for nesting child commands:
it shows help and has no required `value`. `mamba binary <name>` creates another
executable in `bin/`, while `mamba test <name>` creates a grouped test suite for
the matching `lib/<name>.dart` command. Pass `--test` to `mamba command` to create the
matching suite at the same time:

```sh
mamba command greet --test
mamba command admin --group --test
mamba command user lib/admin.dart --append --test
mamba test role lib/admin.dart --append
```

Appended commands and suites share mirrored files: `lib/admin.dart` maps to
`test/admin_test.dart`. Generated tests use `Executor.fake()`. For an action,
`mamba command greet --test` checks help and parser rejection, plus live success
with trimmed output and run-phase validation of empty or whitespace-only values
for the known generated skeleton. Group scaffolds keep generic help and
parser-rejection smoke tests, with no invented required positional.
Standalone `mamba test` also generates only generic help/parser smoke tests: it
cannot infer a custom command's behavior. Add real behavior tests with valid
invocations and assertions about output, effects, and command-specific failures.
Update the scaffold's behavior tests as you customize its implementation.
Run `mamba --help`, `mamba command --help`, or `mamba test --help` for all
scaffolding options.

### Classes and services

Use `mamba class` and `mamba service` from a Dart package root containing a
valid `pubspec.yaml` and package name. They do not search parent directories.
The target package must declare Dart language version 3.13 or newer; append
targets must also have a compatible file-level language override, if present.
These commands do not edit SDK constraints or dependencies or install packages.

```sh
mamba class auth_token
mamba class http_client --kind abstract --directory lib/src/http --test
mamba class session lib/src/auth_token.dart --append --test
mamba service auth
mamba service audit lib/src/services/auth_service.dart --append --test
```

Names must be strict `lower_snake_case`, not PascalCase or kebab-case.
`auth_token` becomes `AuthToken`; both `auth` and `auth_service` produce
`AuthService` in `auth_service.dart`. Classes default to `final`; `--kind`
accepts `plain`, `final`, `interface`, `abstract`, `abstract-interface`, `base`,
or `sealed`. Services are concrete `interface class` declarations, not a
separate contract/implementation pair. Both templates contain only an explicit
zero-argument `const` constructor.

Classes default to `lib/src/`; `--directory` may select another subdirectory
under `lib/`, except `lib/` itself, `lib/components/` and its descendants, or
`lib/src/services/` and its descendants. Services go directly in
`lib/src/services/`, with no directory override or nesting. Paths are relative
to the current package root; traversal and symlinks cannot bypass these rules.
`lib/src/` is a convention, not identifier-level privacy. Imports, public
exports, consumer wiring, and service dependencies remain application-owned;
there is no service container, registration, or lifecycle management.

The optional file positional and `--append` require one another and an existing
eligible `.dart` file. `--directory` cannot be used with append. Neither command
overwrites existing files or offers `--force`. With `--test`, suites mirror the
source path (for example, `test/src/services/auth_service_test.dart`) and append
groups to that library's suite. Each group contains a deliberately **skipped
behavior-test placeholder** to replace, not a passing type-existence assertion.
Add `package:test` yourself first. Standalone `mamba test` remains command-only.

All scaffolds use in-process `analyzer` parsing for syntax checks, including
safe source/test append handling; this does not resolve dependencies or prove
that a package compiles. Unsafe append structures, syntax errors, and
conflicting top-level names are rejected. Only the new class/service generators
also format in-process with `dart_style` and run no subprocesses. Existing
generators keep their CLI interfaces, naming, output locations, and formatter
behavior, including `dart format` subprocesses. See the
[scaffolding guide](https://mamba-docs.onrender.com/guides/getting-started/#scaffold-classes-and-services)
for placement and append details, or run `mamba class --help` and
`mamba service --help`.

### Interactive components

`mamba component <kind> <name>` writes `lib/components/<name>.dart`: a plain
class that encapsulates one Clix-backed interaction behind one async `render`
method. The kinds are `prompt`, `selector`, `picker`, and `indicator`:

```sh
mamba component prompt ask
mamba component selector choose
mamba component picker target
mamba component indicator report
```

```dart
final class AskComponent {
  const AskComponent({this.label = 'Project name'});

  final String label;

  Future<String?> render() async {
    final value = await ClixInput(prompt: label).interact();
    return value.isEmpty ? null : value;
  }
}

// Use await AskComponent().render(); the component is not callable.
```

Clix is Mamba's official toolkit for interactive prompts. It is intentionally
re-exported from `package:mamba/mamba.dart`, with its text prompt named
`ClixInput` to keep `Input` available for Mamba's typed declarations. No separate
Clix dependency or import is needed for these exports. See the
[prompts guide](https://mamba-docs.onrender.com/guides/prompts/) for direct
prompts, confirmations, components, progress, and testing. Text input and
confirmations use ordinary line input. A selector takes an `options` field: enter a number to
choose, or text to filter before choosing a number. The directory picker uses
the same numbered interaction to enter a child, visit the parent, or confirm the
current directory. A blank answer cancels prompts, selectors, and pickers.

`ClixSelector` and `ClixDirectoryPicker` are Mamba's line-based adapters, not
native Clix widgets. They avoid raw-key menus; native Clix `Select` and `Search`
remain available through the export, but are not used by the generated components.

The indicator is generic: `Future<T> render<T>(Future<T> Function() work)` awaits
the work behind a Clix `Spinner`. Mamba's `whileRunning` extension completes on
success, reports failure, and calls `stop()` in `finally` when the work settles.
Clix starts a spinner when it is constructed; `SpinnerType.line` offers ASCII
frames, not escape-free output. See
[terminal interaction guarantees](https://mamba-docs.onrender.com/guides/terminal-guarantees/)
for the source-checked Clix/Chalk versions, password and EOF limitations, and
independent-spinner coordination limits. Line input and injected I/O do not
promise append-only output, a nonterminal fallback, or accessibility
certification; automatic help presentation does not wrap these widgets.

## Quick start

Create an executable such as `bin/hello.dart`:

```dart
import 'package:mamba/mamba.dart';

final class HelloCommand extends Command {
  @override
  String get name => 'hello';

  @override
  String get shortDescription => 'Say hello.';

  @override
  String run(ValueOf valueOf, List<String> args) =>
      'Hello from Mamba!';
}

Future<void> main(List<String> args) => Executor(
  'hello',
  'A small Mamba CLI.',
  '1.0.0',
  [HelloCommand()],
).create().execute(args);
```

Run it with Dart:

```sh
dart run bin/hello.dart hello
dart run bin/hello.dart --help
```

## Usage

### Define commands and inputs

Scalar options can supply typed defaults with `StringOption.withDefault`,
`IntOption.withDefault`, and `DoubleOption.withDefault`. Repeatable defaults
are immutable lists and are replaced, rather than extended, by explicit input.
Accessor leaves also offer `required` and `withDefault` constructors. Command
resolution always skips an option's value, so a value equal to a command name
cannot select that command.

A command declares its syntax in its constructor and receives parsed values in
`run`:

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
  String get shortDescription => 'Add a path.';

  @override
  String run(ValueOf valueOf, List<String> args) {
    final pathValue = valueOf(path);
    final allPaths = valueOf(all);
    final messageValue = valueOf(message);
    return 'Adding ${allPaths ? 'all paths' : pathValue} with: $messageValue';
  }
}
```

Register it with the application executor:

```dart
final executor = Executor(
  'git-like',
  'Manage source changes.',
  '1.0.0',
  [AddCommand()],
).create();
```

`run` is called only after the invocation has been parsed and validated. It may
return a `String`, return `null` for no output, or return a `Future`.
Production execution forwards a returned string unchanged to stdout and writes
nothing for `null`. It assigns the process exit code only when execution
fails.

### Filesystem paths and hosted URLs

Use `FilePathOption('file')` for a file path read as `String?`, or
`FilePathOption.required('file')` for `String`. A file needs a nonempty final
filename other than `.` or `..`; unconstrained `README` and `.env` are valid. Use `FolderPathOption`
for folders ending in `/` (or `\` for Windows paths). The path is preserved exactly, with
no existence check, normalization, quote stripping or home/environment expansion.
Windows drive prefixes and leading backslashes select Windows syntax; otherwise
`/`, `./` and `../` select POSIX, then a backslash selects Windows, with POSIX as
the fallback. Inference is host-independent, not proof of intent: a bare `CON`
is POSIX while `C:\\CON` is rejected as an ordinary Windows device name.
Ordinary Windows and extended drive/UNC filesystem paths are supported, not raw
device namespaces. The `.withDefault` factories validate their strings at registration.

Use `UrlOption('url')` for `UrlValue?` or `UrlOption.required('url')` for
`UrlValue`. URLs require an explicit scheme and nonempty ASCII DNS-style host
or IP literal; localhost, single-label names, punycode and bracketed IPv6 work.
Any valid hosted scheme is allowed, with ports in 0–65535, user-info, paths,
queries and fragments. Unicode is supported outside the host. Malformed escapes,
raw whitespace/control characters and backslashes are rejected rather than
repaired. Scoped IPv6 zone identifiers and IPvFuture literals are not supported.

`UrlValue.parse` validates a URL. Read `.original` for the exact input and `.uri`
for components; `.toString()` and registry default displays deliberately return
`[URL]` to avoid exposing credentials or query secrets. Treat `.original` and
`.uri` as sensitive data. `UrlOption.withDefault` takes an already validated
`UrlValue`, not unchecked text.

`RepeatableFilePathOption`, `RepeatableFolderPathOption`, and `RepeatableUrlOption`
also offer `.required` and
`.withDefault`. Lists are immutable and ordered; omission is null unless a
required/defaulted form is used. Explicit occurrences replace default lists.
`unique: true` rejects exact-text duplicates without case or URI normalization.
The same semantics are available as `FilePathPositional`, `FolderPathPositional`,
and `UrlPositional`. Their constructors (and `.required` factories) are mandatory;
`.optional` and `.withDefault` create discretionary declarations. The
`RepeatedFilePathPositional`, `RepeatedFolderPathPositional`, and
`RepeatedUrlPositional` families add a positive finite `max` maximum, immutable
lists, default replacement, and optional exact-text `unique` checks.

All file option and positional forms retain the supplied `suffixes` list,
for example `suffixes: ['.txt', '.tar.gz']`. Their constructors can be `const`.
An empty list accepts all lexical filenames, including extensionless ones, and
offers all files in completions. **Every suffix must start with a dot**, followed
by at least one character: use `.txt`, `.mod`, or `.tar.gz`, not `txt` or `go.mod`.
The remaining characters must be ASCII letters, digits, dots, underscores, plus
or minus. Invalid suffixes are rejected at registration. **Nonempty suffixes
restrict parsing and defaults as literal, case-sensitive filename endings, and
filter completion suggestions**; they never change token allocation. Carapace emits `$files([.txt, .tar.gz])`,
with the required bracketed array syntax, or `$files` without filters. Folders
use `$directories`; URLs use `$carapace.net.http.Urls`. URL discovery is an HTTP
host/port editing aid, not complete validation or discovery for every accepted
URL scheme. Directory navigation candidates may be incomplete file inputs.
Other shell generators do not gain these dynamic producers.

`MambaPreparedOptions` lives alongside `MambaPreparedFlags` in
`package:mamba/prepared_flags.dart`; both are also exported by the main barrel.
Retain and register `MambaPreparedOptions.file(suffixes: ['.txt'])` for
`--file` / `-f`, `.folder()` for `--folder` / `-F`, and `.url()` for `--url` / `-u`.
Each factory creates a fresh optional declaration; there are no automatic effects.

Mamba receives already-tokenized arguments. Quote paths containing spaces and
URLs containing shell metacharacters as required by your shell; a parser cannot
reconstruct input the shell already split or expanded.

### Configuration ownership

Input declarations carry types and constraint metadata, not value-validation
callbacks. Parser applies regex constraints to the entire supplied token before
typed conversion, including built-in path/file/folder patterns. The registry
checks configured defaults against the same regex metadata at registration, so
invalid defaults still fail before parsing.

Declarations and application configuration retain supplied lists rather than
copying them: suffixes, choices, defaults, group/accessor members, aliases,
commands, input lists, and default command paths. Registry construction validates
those lists. Prefer `const` lists and **do not mutate configuration after
registration**; later mutations are not automatically revalidated. A `const`
constructor called without `const` can still retain a mutable caller-owned list.

Generated registry snapshots and parsed result collections remain immutable.
In particular, fallback lists are frozen when producing parsed values—not when
constructing the declaration. Repeated positional cardinality is validated at
registration so declarations can also be const.

### Input types

| Input | Use |
| --- | --- |
| `NormalPositional` / `ChoicePositional` | Required or optional values in command order. |
| `IntPositional` / `DoublePositional` | Required, optional, or defaulted typed numeric values with range bounds; decimals also support steps. |
| `RepeatedIntPositional` / `RepeatedDoublePositional` | Bounded immutable numeric lists with range bounds, decimal steps, and optional uniqueness. |
| `NormalVariadic` / `ChoiceVariadic` | Validate values supplied after `--`. |
| `BooleanFlag` / `CountFlag` | Valueless switches, aliases, bundles, and verbosity counts. |
| `StringOption`, `IntOption`, `DoubleOption`, `ChoiceOption` | Typed named values with optional aliases, defaults, ranges, or validation. |
| `FilePathOption` / `FolderPathOption` / `UrlOption` | Preserved file/folder paths and validated original-plus-URI URLs. |
| `FilePathPositional` / `FolderPathPositional` / `UrlPositional` | The same typed validation in positional order, with optional/defaulted forms. |
| `RepeatedFilePathPositional` / `RepeatedFolderPathPositional` / `RepeatedUrlPositional` | Bounded, immutable typed positional lists. |
| `Repeatable*Option` | Collect multiple values into typed lists. |
| `PairedOptions` | Require members together and map them by option name. |
| `SelectedOptions<T>` | Map selected pair options to an immutable `Map<String, T>`. |
| `AccessorListOption` and accessor leaves | Parse nested values such as `--database.port 5432` into an immutable map. |

`SelectedOptions<T>` accepts zero or more members by default. Use the required
constructor to require at least one member, and set `single: true` on either
constructor to limit the result to at most one member:

```dart
final json = PairStringOption('json');
final text = PairStringOption('text');

final optionalFormat = SelectedOptions<String>(
  [json, text],
  single: true,
);
final requiredFormat = SelectedOptions<String>.required(
  [json, text],
  single: true,
);
```

The optional form accepts zero or one selection. The required form accepts
exactly one.

Long options accept `--name value` and `--name=value`; short options accept
`-n value` and `-n=value`. A flag-only prefix may precede a final value-taking
short with equals supply, for example `-Vo=file` when `V` and `o` are explicitly
registered. No-equals attachments and separate-value mixed bundles remain unsupported. Unconstrained strings accept
empty and whitespace-containing argv values; explicit validators constrain
content, and literal option-looking text requires inline supply.

Repeated positionals have a positive finite `max` maximum and reserve one
token for each following required positional. Numeric positional families
include `IntPositional`, `DoublePositional`, `RepeatedIntPositional`, and
`RepeatedDoublePositional`; numeric declarations support the corresponding
required, optional, and defaulted forms. Integer and decimal bounds use `range`,
decimals may also use `step`, and repeated numeric declarations use `max` for
token capacity. Their values are assigned structurally; invalid values are not
reallocated to a later positional. See the
[arguments reference](https://mamba-docs.onrender.com/reference/arguments/#integer-and-decimal-positionals)
for examples. Validators check the assigned layout rather than
discovering boundaries. `--` starts a separate immutable raw
trailing list, optionally validated by `Variadic`; it never supplies ordinary
positionals. Trailing values are not read through `valueOf`.

Choice declarations return typed enum members. Ordinary enums retain member-name
syntax; enums implementing `MambaEnumValue` supply exact, case-sensitive `String`
spellings through `value`, without implicit name aliases. Offered spellings must
be unique. See the [options reference](https://mamba-docs.onrender.com/reference/options/)
for a compiling `implements` example.

### Conflicting inputs

Commands can reject incompatible named inputs with `conflicts`. Each map key
conflicts with every name in its list. Names may refer to flags, ordinary,
paired, or selected option members, and accessor leaves use dotted paths.
Positional names, variadics, and accessor group names are not conflict inputs.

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

Conflicts use explicit occurrences, including false-valued negations, rather
than defaults. Applicable global and propagated endpoints may be referenced;
edges inherit by declaration identity through compatible overrides, not just
matching names. Explicit-occurrence tracking stays internal; `valueOf` reads
resolved values without exposing a presence query.
The map belongs to its declaring command; `Executor` does not define conflicts. Registry creation rejects a conflict between a required input
and another input because the other input could never be supplied. When both
inputs are required, the error names both inputs and explains that they cannot
be used together.

### Group commands

Use `GroupCommand` for nested command paths such as `remote add`. Selecting a
group without a child prints that group's help, which lists its children:
`GroupCommand.run` formats the registry the executor handed it. Groups can
propagate flags and options to themselves and all descendants, and select a child by setting
`defaultSubCommandPath`. Defaults are resolved before parsing, so the selected
child receives its own typed inputs and hooks. A nested default can select
another group with a default; invalid paths fail when building the executor.
Calling `GroupCommand.run` directly is a low-level operation and does not
parse inputs or run child hooks. `--help` describes the explicitly named group,
not its default child.

```dart
final class RemoteCommand extends GroupCommand {
  new()
      : super(
          [RemoteAddCommand()],
          propagatedFlags: [
            BooleanFlag('verbose', short: 'V', description: 'Show details.'),
          ],
        );

  @override
  String get name => 'remote';

  @override
  String get shortDescription => 'Manage remotes.';
}
```

### Hooks and context

Import `package:mamba/mamba.dart` for the hook mixins, context types, and
`ProcessedStandardInput`.
Mix `HookRunner` into a command for pre- and post-execution work. Mix
`PersistentHookRunner` into a group to run hooks around descendant commands.
Every group on the resolved command path participates, nested child groups
included, with persistent pre-hooks running sequentially outermost-first.
Persistent post-hooks run concurrently using `Future.wait` with
`eagerError: true`, only after successful setup, `run`, and ordinary `postRun`.
Any failure skips later phases. A concurrent post-hook batch waits for all hooks
on success, but returns on its first observed exception through
`MambaFailureResult.error`; a first observed Dart `Error` escapes instead.
Siblings keep running, and later failures do not replace the result.
`MambaContext` is a typed, executor-scoped scalar state bag that
persistent pre-hooks can share and mutate. Persistent post-hooks receive the
same read-only `MambaReadContext` view as ordinary command hooks. Keys use
`String`, `bool`, `int`, or
`double`; write with the matching sealed wrapper (such as `MambaContextString`)
and read the primitive directly. Context is hook state, not a dependency
container, so collections and domain objects are unsupported.
`MambaReadContext` is the read-only view command hooks and persistent
post-hooks receive: it exposes `get` and nothing else, so a subclass of
`MambaContext` adds members those hooks cannot reach. Environment variables and configuration files remain application
responsibilities.

Construction validates the whole tree and default paths. Command instances may
be shared across configured executors and at multiple tree paths, subject to
normal declaration rules. Shared instances retain mutable command state and
framework-injected metadata; use fresh instances when isolation is required.
Multiple adapters from one configured executor share the retained scalar context.
Overlapping and reentrant executions are allowed, including through different
adapters. They share command instances and context; applications must coordinate
mutable state and effects, or use separate configured executors with fresh
command instances and contexts for isolation.
Recoverable failures remain Exception-only and nonzero statuses are
exception-driven. Post-hooks are not guaranteed failure cleanup; applications
must handle resource cleanup themselves.

### Shell completions

Register the preset completion command to generate Bash, Zsh, Fish,
PowerShell, or Carapace artifacts from the application's registry:

```dart
final completion = CompletionCommand.preset(createFile: null);
```

The Bash artifact requires **bash 4 or newer**; it uses associative arrays to
keep command names scoped to their parent. macOS still ships bash 3.2 as
`/bin/bash`, and sourcing the artifact with it prints a one-line explanation
instead of loading. The full support table is in the [completions
guide](https://mamba-docs.onrender.com/guides/completions/).

Mamba supports these shells:

| Shell | Requires | Verified against |
| --- | --- | --- |
| Bash | 4 or newer | Linux Bash and Homebrew Bash on macOS |
| Zsh | 5.9 or newer | 5.9 on Linux and macOS |
| Fish | 3.7 or newer | 3.7 on Linux, 4.9 on macOS |
| PowerShell | 5.1 or newer | Windows PowerShell 5.1 and pwsh on Windows CI |
| Carapace | any Carapace that reads YAML specs | generated as a spec file, not run by a shell |

CI uses `.github/actions/setup-bash` to select Bash 4+ before shell checks.
On macOS it installs Homebrew Bash and puts it first on `PATH`. Missing,
unreadable, or older Bash fails CI rather than skipping completion tests.
The verified column describes the CI gates, not a claim that every local shell
was executed. Bash and PowerShell also have real runtime regressions. Static
shell relationship/cardinality enforcement remains best-effort; the parser is
authoritative. Distinct PowerShell application/path namespaces are isolated,
but executable registration itself remains case-insensitive. Regenerate and
reinstall artifacts after upgrading. Large stepped-double materialization
remains a deferred resource risk; this milestone adds no enumeration cap.

After adding `completion` to the executor's command list, select the shell and
a shell-appropriate output path:

```sh
dart run bin/hello.dart completion bash ./hello.bash
dart run bin/hello.dart completion carapace ./hello.yaml
```

Pass a callback through the required `createFile` parameter instead of `null`
to route the generated script somewhere else. The callback receives the
validated destination and the script itself. See the completions guide for
direct converter and Carapace platform-writer usage.

## Configuration

`Executor` is the composition root for an application. In addition to its
name, description, version, and commands, it can receive:

- `longDescription` for detailed help;
- root `flags`, `options`, and `accessors` available to every command;
- `defaultCommandPath` for a command to run when no command is selected,
  even when root flags or default-command options are supplied;
- a custom `MambaContext`; and
- a custom `HelpFormatter` or explicit `helpPresentation` color/width overrides.

Commands read an executor accessor through the same retained
`AccessorListOption` instance passed in `accessors`.

Every parser recognizes `--help`/`-h` and `--version`/`-v` without registering
flag declarations. These controls are reported by `ParsedArguments.help` and
`ParsedArguments.version`; their spellings are reserved by the registry.
Help and shell completion consumers advertise them using `Parser.controlFlags`.
The executor registers no ordinary flags by default. Register
`MambaPreparedFlags.verbose` through `flags` to support `--verbose`/`-V`, and
`MambaPreparedFlags.dryRun` to support `--dry-run`. Command-local and propagated
flag declarations are also supported. Application code decides what dry-run
and verbosity mean; `--version` prints the application name followed by the
semantic version supplied to `Executor`.

### Deprecated command aliases

Declare alternate command spellings with `Alias`, for example
`super(aliases: const [Alias('r'), Alias('old-run', deprecated: true)])`
on a command whose canonical `name` is `run`. Replace former string aliases
with `Alias('spelling')`; mark a spelling deprecated when old scripts must keep
working but new invocations should use the canonical name.

An explicit `tool old-run` still runs `run`, but production execution writes:

```text
Warning: command alias "old-run" is deprecated; use "tool run" instead.
```

Warnings go to stderr, one plain-text line per deprecated alias occurrence in
the explicit command path, in path order. Nested aliases each identify their
canonical replacement path. Warnings never change command eligibility, success
status, a failure's exception/status/phase, retained output, or the help/version
hook short-circuit. They also do not reset an existing process exit status.
Canonical and nondeprecated spellings do not warn. An alias used only in a
configured root/group default path does not warn, nor does alias-like text
consumed as an input value, positional, or trailing argument.

Default help lists current aliases and marks deprecated ones with `(deprecated)`
in both the parent command list and the command's own help. All completion
generators omit deprecated aliases from offered command-name candidates while
continuing to accept old paths for subsequent input/child completion. Carapace
represents these accepted paths as hidden commands. Canonical names and current
aliases remain offered; the registry retains all `Alias.deprecated` metadata.
Regenerate installed completion artifacts after marking an alias deprecated.
Custom help formatters remain responsible for their own alias presentation.

With `Executor.fake()`, read the immutable `result.warnings` list instead of
capturing process output. Import `package:mamba/executor.dart` for the
`MambaAliasWarning` type; each warning exposes `alias`, zero-based `tokenIndex`,
immutable canonical `commandPath` (including the application name), and `message`.
Warnings are separate from `MambaSuccessResult.output` and
`MambaFailureResult.error`; fake delivery writes no stdout/stderr and changes no
process exit status. Result constructors snapshot supplied warning collections.

### Help presentation

Default production help honors `NO_COLOR` presence, uses plain text for
redirected stdout, and wraps prose to the terminal width (80 when unavailable).
`fake()` defaults to deterministic plain/80 help. To override either setting,
pass `helpPresentation: HelpPresentation(color: false, width: 72)` to `Executor`.
Standalone `MambaHelpFormatter` also accepts `presentation` and defaults to
color/80 without process detection. Grammar fragments and long single tokens
are kept intact even when wider than the requested prose width.

Custom formatters remain authoritative and can delegate to a formatter with
explicit settings. These settings do not change Clix widgets, Chalk global
state, command output, or diagnostics. See the
[help formatter guide](https://mamba-docs.onrender.com/guides/help-formatter/)
for capability injection, authored structure, and plain fragment helpers.

## Examples

The repository includes a persisted task-list CLI in
[`example/example.dart`](https://github.com/louiss0/mamba/blob/main/example/example.dart):

```sh
dart run example/example.dart create \
  --title "Review pull request" \
  --description "Check the parser changes"
dart run example/example.dart list --status pending
dart run example/example.dart complete 1
```

The task data is stored in the system temporary directory. Use it as a compact
example of typed options, validated positionals, command errors, and a
completion command.

## Buffered standard input

When a selected command uses `HookRunner.preRun`, production execution buffers
stdin from either a pipe or a redirected regular file to EOF, after persistent
setup and before that pre-run hook. Interactive terminal stdin is ignored;
Mamba does not automatically wait for a person to type. An empty redirected
stream is non-null `ProcessedStandardInput` with empty bytes, while absent
input is `null`. Help/version requests and commands without that hook boundary
do not read stdin.

`Executor` accepts at most **32 MiB (33,554,432 bytes)** by default. Configure
`standardInputLimitBytes` with any positive byte count to lower or raise the cap,
or explicitly pass `null` for unlimited buffering:

```dart
final bounded = Executor(
  'tool', 'Import data.', '1.0.0', [ImportCommand()],
  standardInputLimitBytes: 64 * 1024 * 1024,
);
final unlimited = Executor(
  'tool', 'Import data.', '1.0.0', [ImportCommand()],
  standardInputLimitBytes: null,
);
```

Zero and negative limits throw `ArgumentError` during construction. Input at
exactly the cap is accepted; overflow stops collection without truncation and
produces an ordinary stdin/pre-run failure (exit code 1). The selected pre-run
hook, run, and later post-hooks do not execute after overflow. The same limit
applies to supplied `fake(standardInput: ...)` bytes at this lifecycle boundary,
without connecting fake execution to real stdin or process delivery.

This is **bounded buffering, not streaming or a backpressure API**. A producer
that remains under the cap without closing can still prevent execution from
reaching pre-run. `ProcessedStandardInput.bytes` supports raw binary data;
`text`/`utf8Text` and `json` retain strict UTF-8 decoding and reject malformed
input rather than replacing invalid bytes.

## Testing

Use `fake()` in tests instead of the production executor. It returns a
`MambaSuccessResult` or `MambaFailureResult` rather than writing to stdout or
stderr or setting the process exit code through Mamba's delivery boundary.
Commands and hooks still execute: file, network, terminal, and other
application-owned effects are not captured or mocked. Inject mocks for those
services separately. Pass `standardInput` when testing a command that reads buffered input in
`HookRunner.preRun`:

```dart
final result = await Executor(
  'hello',
  'A test CLI.',
  '1.0.0',
  [HelloCommand()],
).fake().execute(['hello']);

expect(result, isA<MambaSuccessResult>().having(
  (result) => result.output, 'output', 'Hello from Mamba!'));

final input = ProcessedStandardInput(utf8.encode('{"enabled":true}'));
final importResult = await Executor(
  'hello',
  'A test CLI.',
  '1.0.0',
  [ImportCommand()],
).fake(standardInput: input).execute(['import']);
```

Import `package:mamba/executor.dart` for `MambaSuccessResult`,
`MambaFailureResult`, and `MambaAliasWarning`, and `package:mamba/processed_standard_input.dart` for injected
stdin. Import `dart:convert` when using `utf8.encode`. Call `create()` only in the
application entry point; it always connects execution to the current process.

Run the package tests with:

```sh
dart test
```

## Project documentation

The complete guides and API reference are available at
[https://mamba-docs.onrender.com/](https://mamba-docs.onrender.com/). The
repository source for the documentation site is in
[`site/`](https://github.com/louiss0/mamba/tree/main/site).

The main library entry point is
[`lib/mamba.dart`](https://github.com/louiss0/mamba/blob/main/lib/mamba.dart).
It uses explicit export lists for ordinary application authoring:

- `Command`, `GroupCommand`, typed input declarations and their handle types;
- `ValueOf`, the typed callback used when implementing `Command.run`;
- `HookRunner`, `PersistentHookRunner`, `ProcessedStandardInput`, and the context
  types, typed keys, and scalar wrappers used by hooks;
- `MambaException` for user-facing command and hook failures;
- `Executor` and `MambaExecutor` for production invocation delivery;
- `MambaPreparedFlags`, `MambaPreparedOptions`, `MambaEnumValue`, and the built-in completion command;
- `HelpFormatter`, `MambaHelpFormatter`, `HelpPresentation`, `HelpTerminalCapabilities`,
  their plain/color fragments, and `MambaColors`;
- `ClixInput`, `ClixSelector`, `ClixDirectoryPicker`, and `ClixSpinnerWork`;
- intentional Clix (excluding its colliding `Input` name), Chalk, and YAML
  convenience exports.

Optional and advanced features require dedicated imports, in addition to the
main entry point when command authoring types are needed:

| Feature | Dedicated import |
| --- | --- |
| `GroupHelp` | `package:mamba/command.dart` |
| Fake-execution results, phases, and exception metadata | `package:mamba/executor.dart` |
| Registry errors and integration failures | `package:mamba/errors.dart` |
| `Parser`, `ParsedArguments`, `MambaParseException` | `package:mamba/parser.dart` |
| Registry lookup, metadata, and path exceptions | `package:mamba/registry.dart` |
| Direct completion converters and Carapace writer | `package:mamba/integrations.dart` |

For explicitly typed custom help callbacks, import `package:mamba/registry.dart`
to name `CommandRegistry`, or let an overridden callback parameter infer its type.

Context and buffered stdin are production hook features, not test-only facilities.
They are exported with the hook mixins so hook authoring needs only the main
import. Production execution renders failure diagnostics in Chalk red (plain
text when Chalk's color level is zero); exception messages and fake-execution
results remain unstyled.

Validation mixins and accumulation interfaces remain implementation plumbing,
not supported application extension points. The explicit `show` lists in
`lib/mamba.dart` are the complete main-entry-point export inventory. Dedicated
source imports are unchanged.

## Development

For the Dart package:

```sh
dart pub get
dart format .
dart analyze --fatal-infos
dart run tool/check_api_docs.dart
dart test
dart run tool/check_examples.dart
```

### Maintenance tools

Run these development tools from the repository root. They validate documentation
and maintain completion fixtures; they are not part of application execution.

| Tool | Purpose | Rewrites tracked files? |
| --- | --- | --- |
| `tool/check_api_docs.dart` | Generates API documentation with `dart doc --validate-links`. Rejects errors and warnings, including broken links and unresolved references. | No; generated pages use a temporary directory that is removed afterward. |
| `tool/check_examples.dart` | Analyzes and compiles every Dart code block in this README, `site/`, and `skills/`, then runs the example assertion tests. Fails if any block lacks a context template or a template reference cannot resolve. | No; its generated workspace is temporary and removed afterward. |
| `tool/regenerate_fixtures.dart` | Regenerates the Bash, Zsh, Fish, PowerShell, and Carapace completion artifacts from the `rig` fixture command tree. | Yes; rewrites `fixtures/rig/completions/`. |

The API documentation checker validates generated documentation, while the
example checker validates Markdown snippets. Separately, `dart test` compiles
and executes the Dart examples in public API doc comments.

`tool/doc_examples/` contains scaffolding templates, not independently runnable
tools. Templates provide imports, enclosing declarations, and application-owned
fixtures that documentation snippets leave implicit. A reference such as
`{{README.md#2}}` inserts the second Dart code block from that document verbatim;
examples are not copied into the templates. Templates ending in
`_test.dart.template` also contain executable assertions. Adding or removing a
Dart code block requires updating the template references. See
[`tool/doc_examples/README.md`](https://github.com/louiss0/mamba/blob/main/tool/doc_examples/README.md) for the format.

After changing a completion generator or the fixture command tree, regenerate
and review the tracked artifacts:

```sh
dart run tool/regenerate_fixtures.dart
git diff -- fixtures/rig/completions/
```

CI runs both documentation checkers and regenerates completion fixtures, failing
if the checked-in artifacts differ from the generated output.

### Documentation site

The documentation site is an Astro Starlight project. To work on it locally:

```sh
cd site
pnpm install
pnpm dev
```

Other documentation commands are `pnpm build`, `pnpm preview`, and `pnpm
test`. See [`site/README.md`](https://github.com/louiss0/mamba/blob/main/site/README.md) for the page generator workflow.

## Contributing

Issues and pull requests are welcome. For code changes, include focused tests
and run formatting, analysis, and the test suite before submitting a pull
request. Documentation changes should update the relevant page under `site/`
and be checked with the documentation build.

## License

Mamba is released under the
[MIT License](https://github.com/louiss0/mamba/blob/main/LICENSE).
