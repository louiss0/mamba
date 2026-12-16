---
title: Completions
description: Generate Bash, Zsh, Fish, PowerShell, and Carapace completions
---

Mamba converts the same validated registry used for parsing and help into
completion artifacts for Bash, Zsh, Fish, PowerShell, and Carapace.

The Bash artifact needs **bash 4 or newer**: it uses associative arrays to keep
command names scoped to their parent. macOS still ships bash 3.2 as
`/bin/bash`, and sourcing the artifact with it prints a one-line explanation
instead of loading. Every other target runs on the shell its name suggests.

| Shell | Requires | Verified against |
| --- | --- | --- |
| Bash | 4 or newer | Linux Bash and Homebrew Bash on macOS |
| Zsh | 5.9 or newer | 5.9 on Linux and macOS |
| Fish | 3.7 or newer | 3.7 on Linux, 4.9 on macOS |
| PowerShell | 5.1 or newer | Windows PowerShell 5.1 and pwsh on Windows CI |
| Carapace | any Carapace that reads YAML specs | generated as a spec file, not run by a shell |

CI installs Homebrew Bash on macOS and requires Bash 4+ before checking
artifacts. Missing, unreadable, or older Bash fails CI; completion tests are
never skipped because of the Bash version.

CI retains syntax gates and real Bash runtime tests, and requires real Windows
PowerShell 5.1 and pwsh isolation regressions. Versions are printed in the jobs.
Unavailable local shells are reported as unverified skips; configuring a CI gate
is not proof that a hosted run has passed. Enforcement of relationships and
finite positional allocation remains best-effort; the parser is authoritative.

Regenerate and reinstall artifacts after upgrading. PowerShell state/helper
names use injective namespaces, so hyphenated/underscored applications and
command paths do not collide; executable registration itself is case-insensitive.
Tiny stepped decimals are emitted as accepted decimal text, not scientific
notation or rounded zeroes. Candidates are checked against the parser's existing
floating-point step alignment; generation does not relax its precision or syntax.
Large stepped-double materialization remains a
deferred resource risk; no new shared enumeration cap is added.

Fish preserves newline-containing choices using static quoted rules. It omits
choices containing tabs: Fish treats a tab as the separator before a completion
description even when the value was quoted. Those choices remain legal exact
Mamba input and stay in registry metadata; supply them manually. This is a
native completion-protocol limitation, not a parsing restriction.

## Completion converters

Import `package:mamba/integrations.dart` for the direct converters and
`CarapaceSpecWriter`, and `package:mamba/registry.dart` when naming record types.
These APIs are not exported by the main application library.
Each converter accepts a `RegistryRecord` and returns the generated artifact:

```dart
final bash = ToBashCompletionConverter(registryRecord).convert();
final zsh = ToZshCompletionConverter(registryRecord).convert();
final fish = ToFishCompletionConverter(registryRecord).convert();
final powerShell = ToPowerShellCompletionConverter(registryRecord).convert();
final carapace = CarapaceSpecConverter(registryRecord).convert();
```

Converters are deterministic and do not inspect live command objects or parse
an invocation.

## Access the registry record

Extend `CompletionCommand` when a command needs the complete application
registry. The executor assigns `registryRecord` after whole-tree validation,
before the completion command can run. Sharing one `CompletionCommand` across
configured executors is allowed, but each construction replaces its record
with that executor's root registry. Use fresh instances for independent
application metadata. Multiple adapters from the same configuration share
its execution state.

The shell and path inputs belong to `CompletionCommand` and cannot be
replaced through its constructor. This example reads those retained positional
handles, selects a converter, and rejects an omitted destination:

```dart
import 'dart:io';

import 'package:mamba/errors.dart';
import 'package:mamba/integrations.dart';
import 'package:mamba/mamba.dart';

final class GenerateCompletionCommand extends CompletionCommand {
  @override
  String get name => 'completion';

  @override
  String get shortDescription => 'Generate a shell completion artifact.';

  @override
  String run(ValueOf valueOf, List<String> args) {
    final selectedShell = valueOf(CompletionCommand.shellInput);
    final path = valueOf(CompletionCommand.pathInput);
    if (path == null) {
      throw MambaException('A destination path is required.');
    }
    final content = switch (selectedShell) {
      .bash => ToBashCompletionConverter(registryRecord).convert(),
      .zsh => ToZshCompletionConverter(registryRecord).convert(),
      .fish => ToFishCompletionConverter(registryRecord).convert(),
      .powershell => ToPowerShellCompletionConverter(registryRecord).convert(),
      .carapace => CarapaceSpecConverter(registryRecord).convert(),
    };
    File(path).writeAsStringSync(content);
    return 'Wrote ${selectedShell.name} completions to $path.';
  }
}
```

Supply `GenerateCompletionCommand()` through the executor's `completionCommand`
property, then invoke it with positional values:

```console
my-cli completion bash ./my-cli.bash
my-cli completion carapace ./my-cli.yaml
```

For Carapace specifically, `CarapaceSpecWriter` can choose the platform's
Carapace spec directory or write to an explicit `outputPath`.

Carapace interprets completion values using its own spec language. A leading
`$` selects a macro (for example, `$files`); ` ||| ` attaches modifiers (for
example, `value ||| $nospace`). It also expands environment references and uses
tabs to separate descriptions. YAML quoting does not disable those rules.
Mamba preserves this native interpretation rather than adding a literal-value
helper or rejecting these choices. Application authors own Carapace-specific
semantics; an exact Mamba enum spelling is not a guarantee that Carapace will
advertise the same literal text. See the upstream
[macro documentation](https://carapace-sh.github.io/carapace-spec/carapace-spec/macros.html)
and [value interpreter](https://github.com/carapace-sh/carapace-spec/blob/master/action.go).

## The preset constructor

`CompletionCommand.preset(...)` supplies Mamba's standard completion command
metadata:

- `completion` as the command name;
- `cmp` and `cpt` as aliases;
- a required `ShellCompletion` positional;
- an optional output-path positional;
- shell-specific path validation.

Its required named `createFile` parameter accepts a callback or `null`. The
callback receives the validated path **and the generated script**, so it decides
what to do with both. Passing `null` uses the default destination handling and
writes the script synchronously to the path.

```dart
final completion = CompletionCommand.preset(createFile: null);
```

Pass a callback to route the artifact somewhere else:

```dart
final completion = CompletionCommand.preset(
  createFile: (path, contents) => store.put(path, contents),
);
```

When the optional path is omitted, the callback receives an empty string. The
default writer has nowhere to put an empty path and rejects the invocation
instead.

## `RegistryRecord` shape

`registryRecord` is an immutable, typed description of the validated command
tree, not an untyped map. `RegistryRecord` describes the application root;
each entry in `commands` is a `RegistryCommand` describing one child command.
Nullable collections mean that the command has no entries of that kind, so
read them with `?? const []` when traversing the tree.

```text
RegistryRecord
|- commands -------- RegistryCommand (recursive)
|- positionals ------ RegistryPositional
|- flags ------------ RegistryFlag
|- options ---------- RegistryOption
|- optionGroups ----- RegistryOptionGroup
`- accessors -------- RegistryAccessor (recursive)
```

The root record has these fields:

| Field | Type | Contents |
| --- | --- | --- |
| `name` | `String` | Canonical application name used to invoke the executable. |
| `description` | `String` | Short description followed by the long description, separated by a blank line when both exist. |
| `commands` | `List<RegistryCommand>?` | Child command records in declaration order. |
| `positionals` | `List<RegistryPositional>?` | Ordered positional declarations. Records produced by `CommandRegistry.toRecord()` leave this `null` on the application root. |
| `variadic` | `RegistryVariadic?` | Validation metadata for trailing values after `--`. |
| `flags` | `List<RegistryFlag>?` | Flags available at this command. |
| `persistentFlags` | `List<RegistryFlag>?` | Flags that converters should also make available to descendants. |
| `options` | `List<RegistryOption>?` | Value-taking options available at this command. |
| `persistentOptions` | `List<RegistryOption>?` | Options that converters should also make available to descendants. |
| `optionGroups` | `List<RegistryOptionGroup>?` | Paired and selected option groups. |
| `accessors` | `List<RegistryAccessor>?` | Recursive trees that become dotted option names. |
| `conflicts` | `Map<String, List<String>>` | Effective identity-inherited syntax conflicts, even when shells cannot fully enforce them. |
| `defaultCommandPath` | `List<String>?` | Canonical default path relative to this scope. |

Records contain declared inputs only. The default help formatter and completion
converters add intrinsic help/version metadata from `Parser.controlFlags`;
those controls are not registered declaration handles.

`CommandRegistry.toRecord()` places each command's effective inherited inputs in
`flags`, `options`, and `accessors`. It currently leaves `persistentFlags` and
`persistentOptions` `null`; those fields let converters also consume manually
assembled records that express inheritance separately.

### `RegistryCommand`

`RegistryCommand` represents one node below the application root. It carries
the same input collections as `RegistryRecord`, plus command-specific identity
and recursion:

| Field | Meaning |
| --- | --- |
| `name` | Canonical token that selects the command. |
| `description` | Combined short and optional long help text. |
| `aliases` | Alternative tokens that select the same command. |
| `commands` | Direct child commands; traverse recursively for deeper paths. |
| `positionals` | Positional inputs in parse order. |
| `variadic` | Trailing values accepted after `--`. |
| `flags` / `options` | Inputs available on this command. |
| `persistentFlags` / `persistentOptions` | Inputs inherited by descendants when supplied explicitly in a record. |
| `optionGroups` | Paired and selected relationships owned by this command. |
| `accessors` | Dotted option trees available on this command. |
| `conflicts` / `defaultCommandPath` | Effective syntax conflicts and canonical relative default path. |

Manual `RegistryRecord` literals now supply `conflicts` (an empty map if none)
and `defaultCommandPath` (nullable). `RegistryCommand` accepts optional equivalents.

Build the command path while descending through `commands`. Completion
converters use that path to distinguish identically named inputs belonging to
different commands.

### `RegistryPositional`

`RegistryPositional` describes one positional input. Its location in the list
is its parse position.

| Field | Meaning |
| --- | --- |
| `name` | Human-readable input name used by help and completion descriptions. |
| `required` | Whether the positional must be supplied. |
| `description` | Optional help text. |
| `choices` | Exact offered enum spellings when the positional is choice-backed. |
| `defaultValue` | Default rendered as text; repeated defaults are comma-separated. |
| `repeatable` | `true` for a repeated positional and `null` otherwise. |
| `max` | Maximum number of values a repeated positional accepts. |
| `pattern` | Regular-expression source used to validate non-choice values. |

Use `choices` for finite completion candidates. `pattern` describes
validation, but shells generally cannot turn an arbitrary regular expression
into useful candidates.

### `RegistryFlag`

`RegistryFlag` describes a named input that consumes no following value:

| Field | Meaning |
| --- | --- |
| `name` | Long spelling without the leading `--`. |
| `short` | Optional one-character spelling without the leading `-`. |
| `defaultValue` | Boolean default for a `BooleanFlag`; `null` for other flag kinds. |
| `negatable` | Whether a boolean flag also accepts `--no-<name>`. |
| `hidden` | Whether completion output should omit the flag. |
| `description` | Optional help text shown beside the candidate. |

`defaultValue` and `negatable` are nullable because count flags do not have
boolean semantics. A hidden flag remains parseable even though converters do
not advertise it.

### `RegistryOption`

`RegistryOption` describes a named input that consumes a value. Its fields
cover spelling, cardinality, validation, and group relationships:

| Field | Meaning |
| --- | --- |
| `name` / `short` | Long and optional one-character spellings, without dashes. |
| `required` | Whether the option must occur. |
| `hidden` | Whether completion output should omit the option. |
| `description` | Optional help text shown beside the candidate. |
| `valueType` | One of `string`, `int`, `double`, or `choice`. |
| `repeatable` | `true` when the option can occur more than once; otherwise `null`. |
| `unique` | `true` when repeated values may not repeat; otherwise `null`. |
| `choices` | Exact offered enum spellings, including MambaEnumValue values. |
| `defaultValue` | Default rendered as text; list defaults are comma-separated. |
| `pattern` | Regular-expression source for string validation. |
| `min` / `max` | Inclusive numeric bounds when range validation is present. |
| `step` | Required numeric interval when step validation is present. |
| `pairedOptions` | Names of all members in the same paired group. |

Converters can offer `choices` directly and may derive bounded numeric
candidates from `min`, `max`, and `step`. `pairedOptions` lets a converter
recognize that selecting one member requires the other members as well.

### `RegistryOptionGroup`

`RegistryOptionGroup` preserves a `PairedOptions` or `SelectedOptions` declaration:

| Field | Meaning |
| --- | --- |
| `required` | Requires all paired members or at least one selected member. |
| `single` | Limits a selected group to at most one member; always false for paired groups. |
| `members` | Option names belonging to the group, in declaration order. |

Every member also appears in `options`. In registry-produced records, its
`pairedOptions` lists the partners for a paired group and is empty for a
selected group, so consumers infer the group kind from member metadata.
A required selected group does not make every member individually mandatory.
The current converters do not enforce group selection or exclusivity in shell
completions; the record preserves those relationships for consumers.

### `RegistryAccessor`

`RegistryAccessor` is a recursive tagged object. A group is an intermediate
branch, while a value is a completable leaf:

| `kind` | Populated fields | Meaning |
| --- | --- | --- |
| `group` | `name`, `hidden`, `description`, `options` | A named branch containing more accessors. |
| `value` | `name`, `valueType`, `required`, `description`, `choices`, `defaultValue`, `pattern` | A leaf that consumes a value. |

Join ancestor names with `.` to obtain the long option spelling. For example,
a `server` group containing a `tls` group containing a `certificate` value
becomes `--server.tls.certificate`. `hidden` belongs to groups, so hiding a
group hides its descendant leaves. Leaf `valueType` uses the same `string`,
`int`, `double`, and `choice` values as `RegistryOption`. Each leaf retains its
independent requiredness. Manual `RegistryAccessor.value` construction defaults
`required` to false; set it explicitly for mandatory leaves. Hidden metadata is
visibility, not an authorization boundary.

Use the record's named getters and ordinary list traversal to inspect the
root and descendants:

```dart
void visitCommand(RegistryCommand command, List<String> parentPath) {
  final path = [...parentPath, command.name];
  print('${path.join(' ')}: ${command.description}');

  for (final option in command.options ?? const <RegistryOption>[]) {
    print('--${option.name}: ${option.valueType}');
  }
  for (final child in command.commands ?? const <RegistryCommand>[]) {
    visitCommand(child, path);
  }
}

for (final command in registryRecord.commands ?? const <RegistryCommand>[]) {
  visitCommand(command, [registryRecord.name]);
}
```
