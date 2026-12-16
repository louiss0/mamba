---
title: Completion generation
description: Reference for completion integrations, shell artifacts, converters, and registry inputs
---

Completion generation produces static shell completion artifacts from a
registry record. The completion-generation integration is the
`CompletionCommand` object supplied through `Executor.completionCommand`; the
`completion` command path is the root invocation installed by the executor.

Executor ownership, installation order, reuse, collision behavior, and hook
restrictions are defined by the [executor reference](/reference/executor/).
This page defines completion-specific machinery.

## `CompletionCommand`

`CompletionCommand` is a `base` integration class exported by
`package:mamba/mamba.dart`. It is not an ordinary `Command` and cannot appear
in application command arrays.

| Constructor | Behavior |
| --- | --- |
| `CompletionCommand({createFile, longDescription, aliases})` | Creates an integration with destination handling and optional metadata customization. |
| `CompletionCommand.preset({createFile, longDescription})` | Uses the standard long description and the aliases `cmp` and `cpt`. |

The canonical command name is `completion`; the short description is
`Generate completion for various shells`. Subclasses may override metadata and
behavior. The input declarations are fixed.

### Invocation inputs

| Input | Type | Meaning |
| --- | --- | --- |
| `shell` | mandatory `ChoicePositional<ShellCompletion>` | Selects `bash`, `zsh`, `fish`, `powershell`, or `carapace`. |
| `path` | optional positional | Selects the destination path. It may be omitted only when a custom writer accepts an empty path. |
| `--force` | boolean flag | Replaces an existing filesystem destination when the default writer is used. |

The retained declarations are `CompletionCommand.shellInput`,
`CompletionCommand.pathInput`, and `CompletionCommand.forceInput`.

### Path validation

When `path` is non-empty, it must satisfy both rules:

1. the path ends in the selected shell's extension;
2. the final file name, without that extension, contains the application name
   from the registry record.

| Shell spelling | Extension | Artifact kind |
| --- | --- | --- |
| `bash` | `.bash` | Bash completion script |
| `zsh` | `.zsh` | Zsh completion script |
| `fish` | `.fish` | Fish completion script |
| `powershell` | `.ps1` | Native PowerShell completer |
| `carapace` | `.yaml` | Carapace YAML spec |

A custom writer still receives the validated path. It receives an empty string
when the path positional is omitted.

### Destination handling

`CompletionFileWriter` is:

```dart
typedef CompletionFileWriter = void Function(String path, String contents);
```

Omitting `createFile` selects the default filesystem writer. That writer:

- requires a non-empty path;
- creates missing parent directories;
- refuses an existing destination unless `--force` is supplied;
- without `--force`, creates the destination exclusively before writing;
- with `--force`, writes a uniquely named temporary sibling first, flushes it,
  renames it over the destination, and removes the temporary file if it remains.

Generation completes before destination handling begins, so rejected generation
does not leave a partial artifact. A custom writer owns all destination effects;
`--force` is not forwarded to it. Callback exceptions follow the ordinary
command failure boundary.

## Artifact support and limits

Artifacts are deterministic static completion aids generated from registry
metadata. They do not parse a live invocation, inspect command implementation
objects, or replace parser validation. Regenerate artifacts after declaration
changes.

| Target | Supported baseline | Target-specific facts |
| --- | --- | --- |
| Bash | Bash 4 or newer | The script refuses to load on older Bash because associative arrays scope command names. macOS `/bin/bash` is commonly Bash 3.2. |
| Zsh | Zsh 5.9 or newer | The script emits `#compdef` metadata and registers a generated completion function for the application. |
| Fish | Fish 3.7 or newer | Newline-containing choices are preserved through quoted static rules. Choices containing tabs are omitted because Fish treats tab as the completion-description separator. |
| PowerShell | PowerShell 5.1 or newer | The artifact registers a native argument completer. Generated state and helper names use injective namespaces so hyphenated or underscored paths do not collide; executable registration is case-insensitive. |
| Carapace | Carapace spec consumer | The artifact is YAML spec data rather than a script run directly by one shell. Carapace interprets macros, environment references, tabs, and modifiers in its own spec language. |

Finite choices are exact, case-sensitive spellings. Deprecated aliases remain
accepted by the parser but are not offered as completion candidates. Hidden
inputs remain parseable but are not advertised.

Numeric candidates derived from inclusive bounds and steps are emitted only
when they align with the parser's decimal step validation. Large stepped-decimal
ranges can materialize many candidates; conversion has no shared enumeration
cap.

Shell enforcement of requiredness, conflicts, option-group relationships, and
finite positional allocation is best-effort. The parser is authoritative.

## Direct converters

Import `package:mamba/integrations.dart` for direct converters. They are not
exported by the main application library. Each converter accepts a registry
record and implements `convert()` without touching the filesystem:

```dart
String artifactFor(ShellCompletion shell, RegistryRecord registryRecord) =>
  switch (shell) {
    .bash => ToBashCompletionConverter(registryRecord).convert(),
    .zsh => ToZshCompletionConverter(registryRecord).convert(),
    .fish => ToFishCompletionConverter(registryRecord).convert(),
    .powershell => ToPowerShellCompletionConverter(registryRecord).convert(),
    .carapace => CarapaceSpecConverter(registryRecord).convert(),
  };
```

The converters add intrinsic help/version controls to the record's declared
inputs. They expect valid registry metadata. In application integrations, use
the `registryRecord` assigned by the executor rather than constructing registry
machinery directly.

### Carapace writer

`CarapaceSpecWriter` is a filesystem convenience wrapper around
`CarapaceSpecConverter`:

```dart
File writeCarapaceSpec(RegistryRecord registryRecord) =>
  CarapaceSpecWriter(
    CarapaceSpecConverter(registryRecord),
    outputPath: 'build/my-cli.yaml',
  ).write();
```

The writer creates missing parents, overwrites an existing file at its resolved
path, and returns the written `File`. Without `outputPath`, it resolves the
platform Carapace spec directory:

| Platform | Base directory |
| --- | --- |
| Windows | `%APPDATA%` |
| macOS | `~/Library/Application Support` |
| Linux and other systems | `$XDG_CONFIG_HOME`, or `~/.config` when unset |

It appends `carapace/specs/<application>.yaml`. `development: true` instead
resolves below the system temporary directory. Missing home/configuration
environment data and filesystem failures are reported as integration failures.

## Registry data consumed by completion generation

Completion generation consumes the command tree and input metadata as data.
Exact Dart definitions live in `package:mamba/registry.dart`; applications
normally encounter them through an integration's assigned `registryRecord`.
Nullable collections mean no entries.

### Root record fields

| `RegistryRecord` field | Completion use |
| --- | --- |
| `name` | Application spelling, generated identifiers, path validation, and artifact text. |
| `description` | Root candidate and artifact description text. |
| `commands` | Recursive command routing and command candidates. |
| `positionals` | Root positional candidates and ordering metadata. |
| `variadic` | Post-`--` choice and validation metadata. |
| `flags` / `persistentFlags` | Valueless input spellings, defaults, negation, visibility, and propagation metadata. Registry-produced snapshots resolve propagation into effective collections and leave persistent fields null. |
| `options` / `persistentOptions` | Value input spellings, cardinality, choices, validation, file/URL metadata, and propagation metadata. Registry-produced snapshots resolve propagation into effective collections and leave persistent fields null. |
| `optionGroups` | Paired and selected relationships where a target can represent them. |
| `accessors` | Dotted input trees and leaf completion metadata. |
| `conflicts` | Relationship metadata preserved for shell-side best-effort handling. |
| `defaultCommandPath` | Canonical default-path metadata preserved in the command surface. |

`version`, manual documentation metadata, and `authoredPages` are not
completion artifact inputs. `inputScopes` is primarily manual-generation
machinery; completion converters consume the flattened input collections.

### Command record fields

Each recursive `RegistryCommand` uses the same input collections plus:

| `RegistryCommand` field | Completion use |
| --- | --- |
| `name` | Canonical command token and path segment. |
| `description` | Candidate description text. |
| `aliases` | Accepted command spellings; non-deprecated aliases may be offered. |
| `commands` | Recursive child routing. |
| `propagatesInputs` / `isGroup` | Structural metadata for command trees. |

### Input record fields

Completion targets consume these exact fields when present:

| Record type | Fields |
| --- | --- |
| `RegistryPositional` | `name`, `required`, `description`, `choices`, `defaultValue`, `repeatable`, `max`, `range`, `step`, `pattern`, `valueType`, `allowedSchemes`, `suffixes`, `unique` |
| `RegistryVariadic` | `description`, `choices`, `pattern` |
| `RegistryFlag` | `name`, `short`, `defaultValue`, `negatable`, `hidden`, `description` |
| `RegistryOption` | `name`, `short`, `required`, `hidden`, `description`, `valueType`, `repeatable`, `unique`, `choices`, `defaultValue`, `pattern`, `min`, `max`, `step`, `pairedOptions`, `allowedSchemes`, `suffixes` |
| `RegistryOptionGroup` | `required`, `single`, `description`, `members` |
| `RegistryAccessor` group variant | `name`, `hidden`, `description`, recursive `options` |
| `RegistryAccessor` value variant | `name`, `valueType`, `required`, `description`, `choices`, `defaultValue`, `pattern`, `min`, `max`, `step` |

`valueType` uses `string`, `int`, `double`, `choice`, `file`, `folder`,
`path`, or `url`. File suffixes are literal case-sensitive restrictions and
completion filters. URL scheme restrictions are advisory completion metadata,
not a replacement for parser validation.
