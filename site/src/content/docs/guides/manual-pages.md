---
title: Manual pages
description: Generate, install, and customize manual pages
---

Mamba can generate a manual tree from the same validated command surface used
for parsing and help. As an application author, you expose that machinery by
supplying a manual-generation integration to the executor.

The authoritative machinery contract is in the
[manual generation reference](/reference/manual-generation/). Declaration
syntax for rich content is in the
[manual documentation reference](/reference/manual-documentation/).

## Add manual generation

Supply `ManualCommand.preset()` through the executor's `manualCommand`
property:

```dart
import 'package:mamba/mamba.dart';

Future<void> main(List<String> args) => Executor(
  'my-cli',
  'Manage application resources.',
  '1.0.0',
  [],
  manualCommand: ManualCommand.preset(),
).create().execute(args);
```

The executor installs the root `manual` command path. The preset also has the
`manpages` alias.

## Generate into an explicit root

Pass `--output-root` when you want exact control over the destination. The
value is the manual root that directly contains section folders such as `man1`,
not the `man1` folder itself:

```console
my-cli manual --output-root ./dist/man
```

The generated tree is flat within each section folder. Command hierarchy is
encoded in page names instead of nested directories:

```text
dist/man/
├── man1/
│   ├── my-cli.1
│   ├── my-cli-cache.1
│   └── my-cli-cache-clear.1
├── man5/
│   └── my-cli-config.5
└── man7/
    └── my-cli-overview.7
```

If any generated destination already exists, the command fails before writing
unless `--force` is supplied:

```console
my-cli manual --output-root ./dist/man --force
```

Directories at generated page paths are never replaced.

## Use the default manual root

Omit `--output-root` to use operating-system-aware defaults:

```console
my-cli manual --force
```

On Linux and macOS, an executable installed in a `bin` directory prefers the
adjacent prefix's `share/man` directory when it is writable. Otherwise Mamba
uses a user-local fallback and warns when that fallback replaced a preferred
prefix location. On Windows, Mamba prefers a `man` directory beside the
executable and falls back below `%LOCALAPPDATA%`. Windows has no native system
manual infrastructure, so generated pages are files for use by tools such as
WSL, MSYS2, groff, mandoc, or Pandoc.

Use explicit roots for packaging and repeatable builds. The exact platform
matrix is normative in the
[manual generation reference](/reference/manual-generation/#default-manual-roots).

## Inspect generated pages

On systems whose `man` implementation supports selecting a manual hierarchy,
point it at the root explicitly:

```console
man -M ./dist/man my-cli
man -M ./dist/man my-cli-cache-clear
```

Installing pages into a root already present in `MANPATH` or the system manual
configuration makes them discoverable without `-M`. Installation and packaging
rules belong to the target operating system or package manager.

## Advanced: choose the macro language

Mamba owns manual-page formatting and chooses the macro language for you:
macOS generates semantic `mdoc(7)` source — the format its mandoc-based
system viewer renders natively — and every other platform generates
traditional `man(7)` source, the only format with reliable renderer coverage
on Linux and Windows. End users can override the selection per invocation with
the `--format` option:

```console
my-cli manual --output-root ./dist/man --format mdoc
```

Both formats produce the same manual-tree shape and page identities. They
differ only in macro language. Publication metadata such as the revision date
and source version is supplied through the `ManualCommand` constructor:

```dart
final manual = ManualCommand.preset(
  date: '2026-01-31',
  source: 'my-cli 1.0.0',
  manualTitle: 'My CLI User Manual',
);
```

Supply the configured integration through `manualCommand` as usual.

## Advanced: author manual documentation metadata

Commands and the application root can declare examples, exit statuses,
environment variables, files, references, additional sections, and authored
non-command pages:

```dart
final executor = Executor(
  'my-cli',
  'Manage application resources.',
  '1.0.0',
  [],
  examples: const [
    DocumentationExample(
      literal: 'my-cli status --json report.json',
      description: 'Write a *structured* status report.',
    ),
  ],
  environmentVariables: const [
    DocumentationEnvironmentVariable(
      'MY_CLI_CONFIG',
      'Configuration file used when `--config` is not supplied.',
    ),
  ],
  files: const [
    DocumentationFile(
      'my-cli.toml',
      'Project configuration discovered in the working directory.',
    ),
  ],
  authoredPages: const [
    AuthoredManualPage(
      name: 'my-cli-config',
      section: ManualSection.fileFormats,
      shortDescription: 'Configuration file format.',
    ),
  ],
  manualCommand: ManualCommand.preset(),
);
```

Environment-variable and file documentation propagates to descendant command
pages. Examples, exit statuses, references, and additional sections remain at
the scope where they are declared. See the
[manual documentation reference](/reference/manual-documentation/) for the
complete declaration vocabulary.

## Advanced: customize the integration

`ManualCommand` is a `base` class. Subclass it when metadata or behavior must
change, and supply the subclass through `manualCommand`. Its `--output-root`
and `--force` input contract is fixed; use a formatter for generation-policy
customization where possible. Hooks do not apply to integration commands.
