---
title: Manual generation
description: Reference for manual-generation integrations, manual trees, formatters, and filesystem behavior
---

Manual generation produces manual pages from a registry record. The
manual-generation integration is the `ManualCommand` object supplied through
`Executor.manualCommand`; the `manual` command path is the root invocation
installed by the executor.

Executor ownership, installation order, reuse, collision behavior, and hook
restrictions are defined by the [executor reference](/reference/executor/).
Declaration syntax for authored content is defined by the
[manual documentation reference](/reference/manual-documentation/). This page
defines generation, formatting, output layout, and filesystem behavior.

## `ManualCommand`

`ManualCommand` is a `base` integration class exported by
`package:mamba/mamba.dart`. It is not an ordinary `Command` and cannot appear
in application command arrays.

| Constructor | Behavior |
| --- | --- |
| `ManualCommand({formatter, longDescription, aliases})` | Creates an integration with an optional formatter and metadata customization. |
| `ManualCommand.preset({formatter})` | Uses the standard long description and the `manpages` alias. |

The canonical command name is `manual`; the short description is
`Generate manual pages`. Subclasses may override metadata and behavior. The
input declarations are fixed.

### Invocation inputs

| Input | Type | Meaning |
| --- | --- | --- |
| `--output-root` | optional string option | Selects the exact manual root that will contain `manN` section folders. |
| `--force` | boolean flag | Permits replacement of existing files at generated page paths. |

The retained declarations are `ManualCommand.outputRootInput` and
`ManualCommand.forceInput`. `--output-root` is not a `man1` section folder;
it is the directory containing that folder.

## Manual tree layout

A generated manual tree contains flat section folders below the manual root:

```text
<manual-root>/
├── man1/
│   ├── my-cli.1
│   └── my-cli-child.1
├── man5/
│   └── my-cli-config.5
└── man7/
    └── my-cli-overview.7
```

Command pages use section 1. Their page names join command-path segments with
hyphens: the path `cache clear` below `my-cli` becomes
`man1/my-cli-cache-clear.1`. Authored pages use their declared name and section
1, 5, or 7.

The root application page is always generated. Every executable leaf command
page is generated. A group page is generated only when the group carries useful
manual content: a long description, a default command path, propagated inputs,
or at least one exit status, example, environment variable, documented file,
reference, or additional section.

Authored pages describe non-command topics such as configuration formats or
overview documentation. Duplicate generated page paths are registry errors.

## Formatter API

`ManPageFormatter` is the public formatting contract:

```dart
abstract class ManPageFormatter {
  List<GeneratedManualPage> format(RegistryRecord registry);
}
```

`format` is pure generation: it returns pages without touching the filesystem.
Each `GeneratedManualPage` contains:

| Field | Meaning |
| --- | --- |
| `path` | Portable forward-slash path below the manual root, such as `man1/my-cli.1`. |
| `contents` | Complete manual-page source text. |

Mamba exports two implementations from the main application library:

| Formatter | Macro language | Publication metadata |
| --- | --- | --- |
| `MambaManPageFormatter` | Traditional `man(7)` | Optional `date`, `source`, and `manualTitle` rendered in `.TH`. |
| `MambaMdocPageFormatter` | Semantic `mdoc(7)` | Optional `date` rendered by `.Dd` and `source` rendered by `.Os`. |

```dart
final traditional = ManualCommand.preset(
  formatter: const MambaManPageFormatter(
    date: '2026-01-31',
    manualTitle: 'My CLI User Manual',
  ),
);

final semantic = ManualCommand.preset(
  formatter: const MambaMdocPageFormatter(
    date: '2026-01-31',
    source: 'my-cli 2.0.0',
  ),
);
```

When a source is absent, both implementations derive one from the registry as
`<application> <version>` when a version exists. `MambaMdocPageFormatter` uses
`$Mdocdate$` when no date is supplied. Publication metadata must be single-line.

## Generated content

Both formatters derive their command hierarchy, input contracts, and prose from
the same registry record. They include intrinsic help/version controls in input
documentation even though those controls are not application declarations.

Generated command pages contain the applicable standard sections for their
content, including:

- `NAME`
- `SYNOPSIS`
- `DESCRIPTION`
- `ARGUMENTS`
- `OPTIONS`
- `COMMANDS` for useful group pages
- `EXIT STATUS`
- `ENVIRONMENT`
- `FILES`
- `EXAMPLES`
- authored additional sections
- `SEE ALSO`

Input entries use stable contract annotations for kind, requiredness,
cardinality, uniqueness, choices, ranges, steps, suffixes, URL schemes, and
defaults. Executable leaf pages automatically document status `0` as success
and status `1` as command-line parsing or validation failure. Authored entries
for status `0` or `1` replace the corresponding automatic text; other authored
entries augment it. Entries are ordered numerically.

Environment-variable and file documentation propagate cumulatively from root
and group scopes to descendants. Examples, exit statuses, references, and
additional sections are scope-local. Aliases and default command paths are
explained in generated description prose.

Lightweight markup in descriptions and documentation metadata is interpreted
as manual markup. Unsupported or ambiguous markup remains plain text. The
`mdoc` formatter lowers supported typed inline documentation to semantic
macros; richer typed block typography is not guaranteed to be semantically
distinct in every implementation.

## Writing behavior

The integration formats all pages before writing. It then preflights every
target below the selected root:

1. if any exact generated page path is a directory, generation fails and no
   directory is replaced;
2. without `--force`, if any exact generated page path already exists,
   generation fails before writing;
3. if a section-folder parent path exists as a non-directory, generation
   fails;
4. otherwise missing parent directories are created and pages are written with
   flushed contents.

With `--force`, existing files at exact generated paths are overwritten in
place. `--force` does not permit directory replacement and does not repair a
section path that is a file.

A successful run reports the number of generated pages and selected root. If
default-root probing selected a warned fallback, the warning is appended to the
successful output.

## Default manual roots

When `--output-root` is supplied, its exact value is used and no default probing
occurs. When it is omitted, probing uses the resolved executable location and
writability probes.

### Windows

| Condition | Selected root | Warning |
| --- | --- | --- |
| `<resolved executable directory>\man` is writable | That beside-executable `man` directory | None |
| Beside-executable root is not writable and `%LOCALAPPDATA%` is non-empty | `%LOCALAPPDATA%\<application>\man` | Warns that the per-user application manual root is used |
| `%LOCALAPPDATA%` is missing or empty when needed | No root | Failure instructing the user to pass `--output-root` |

:::note[Windows has no system manual infrastructure]

Generated files are for use by manual renderers or environments such as WSL,
MSYS2, groff, mandoc, or Pandoc.

:::

### Linux

| Executable/probing condition | Selected root | Warning |
| --- | --- | --- |
| Executable directory is named `bin` and `<prefix>/share/man` is writable | `<prefix>/share/man` | None |
| Executable directory is named `bin` but `<prefix>/share/man` is not writable | `$XDG_DATA_HOME/man`, or `$HOME/.local/share/man` when `XDG_DATA_HOME` is absent | Warns that discovery may depend on `PATH` or `MANPATH` |
| Executable directory is not named `bin` | `$XDG_DATA_HOME/man`, or `$HOME/.local/share/man` when `XDG_DATA_HOME` is absent | None |
| Neither `XDG_DATA_HOME` nor `HOME` supplies a user data location | No root | Failure instructing the user to pass `--output-root` |

### macOS

| Executable/probing condition | Selected root | Warning |
| --- | --- | --- |
| Executable directory is named `bin` and `<prefix>/share/man` is writable | `<prefix>/share/man` | None |
| Executable directory is named `bin` but `<prefix>/share/man` is not writable | `$HOME/.local/share/man` | Warns that discovery may depend on `PATH` or `MANPATH` |
| Executable directory is not named `bin` | `$HOME/.local/share/man` | None |
| `HOME` is missing or empty | No root | Failure instructing the user to pass `--output-root` |

:::note[How writability probing works]

Probing finds the nearest existing directory in the candidate path and creates
then removes a unique temporary probe file. It does not create the manual root
merely to test writability.

:::

## Direct formatter use

A formatter can be used independently of filesystem delivery when a registry
record is already available:

```dart
List<GeneratedManualPage> formatPages(RegistryRecord registryRecord) =>
  const MambaManPageFormatter().format(registryRecord);
```

The formatter does not select roots, create directories, preflight collisions,
or write files. In ordinary application customization, pass the formatter to
`ManualCommand` rather than replacing the integration's filesystem behavior.

## Registry data consumed by manual generation

Manual generation consumes identity, command hierarchy, input contracts, and
manual documentation metadata as data. Exact Dart definitions live in
`package:mamba/registry.dart`; applications normally encounter them through an
integration's assigned `registryRecord`. Nullable collections mean no entries.

### Root record fields

| `RegistryRecord` field | Manual-generation use |
| --- | --- |
| `name` | Root page name, page-name prefix, publication source, and default per-user application folder. |
| `version` | Default publication source. |
| `shortDescription` / `longDescription` | Root `NAME` and `DESCRIPTION` content. |
| `exitStatuses` | Root authored exit-status documentation. |
| `examples` | Root `EXAMPLES` content. |
| `environmentVariables` | Root `ENVIRONMENT` content, propagated to descendants. |
| `files` | Root `FILES` content, propagated to descendants. |
| `seeAlso` | Root `SEE ALSO` content. |
| `additionalSections` | Root authored sections. |
| `authoredPages` | Non-command pages and their metadata. |
| `commands` | Recursive derived command pages. |
| `positionals` / `variadic` | Root synopsis and `ARGUMENTS` content. |
| `inputScopes` | Root input provenance and generated `OPTIONS` subsections. |
| `flags` / `options` / `accessors` / `optionGroups` | Input synopsis, option entries, relationships, and fallback input metadata. |
| `conflicts` | Input-relationship documentation. |
| `defaultCommandPath` | Root default-path prose. |

### Command record fields

| `RegistryCommand` field | Manual-generation use |
| --- | --- |
| `name` / `aliases` | Page names, synopsis paths, child-command entries, and alias prose. |
| `shortDescription` / `longDescription` | `NAME`, `DESCRIPTION`, and child summaries. |
| `exitStatuses` / `examples` / `seeAlso` / `additionalSections` | Scope-local generated sections. |
| `environmentVariables` / `files` | Scope-local documentation that also propagates downward. |
| `commands` | Recursive command pages and group child lists. |
| `positionals` / `variadic` | Synopsis and `ARGUMENTS` content. |
| `inputScopes` | Input provenance and grouped `OPTIONS` subsections. |
| `flags` / `options` / `accessors` / `optionGroups` | Input synopsis, entries, relationships, and fallback input metadata. |
| `conflicts` | Input-relationship documentation. |
| `defaultCommandPath` | Group default-path prose. |
| `propagatesInputs` / `isGroup` | Group-page usefulness and rendering shape. |

`persistentFlags` and `persistentOptions` are not the manual formatter's normal
inheritance input. Registry-produced snapshots already resolve effective inputs
into command input collections and `inputScopes`.

### What the reader sees

Input metadata never appears as raw record fields. It surfaces in four places:
synopsis notation, per-entry contract annotations, `OPTIONS` subsection
provenance, and relationship entries. The examples below come from a real
generated page.

#### Synopsis notation

The `SYNOPSIS` section is a structural grammar derived from declarations:

```text
sift query [--stream] [(--verbose)+] [--color|--no-color]
  [--max-count MAX-COUNT] [--sort (line|timestamp|severity)]
  [--since SINCE --until UNTIL]
  [(--json JSON|--yaml YAML|--csv CSV)]
  [((--include INCLUDE)+|(--exclude EXCLUDE)+){1,2}]
  [--filter.timezone TIMEZONE]
  EXPRESSION [SOURCES{0,4}] [--] [...]
```

| Declaration feature | Rendered form |
| --- | --- |
| Required positional | Uppercase placeholder, unbracketed: `EXPRESSION` |
| Optional positional | Bracketed: `[SOURCES{0,4}]` |
| Finite choices | Inline alternation instead of a placeholder: `(line\|timestamp\|severity)` |
| Repeatable positional | Cardinality suffix `{min,max}`; `min` is 1 when required, 0 otherwise |
| Count flag | One-or-more quantifier: `(--verbose)+` |
| Negatable boolean flag | Both spellings: `--color\|--no-color` |
| Option value | Uppercase placeholder: `--max-count MAX-COUNT` |
| Paired group | Members sequenced in one bracket: `[--since SINCE --until UNTIL]` |
| Selected group, at most one | Alternatives: `(--json JSON\|--yaml YAML\|--csv CSV)` |
| Selected group, one or more | Alternatives with cardinality: `(...){1,2}` |
| Repeatable group member | The member carries its own `(...)+` quantifier |
| Accessor leaf | Dotted spelling: `--filter.timezone TIMEZONE` |
| Variadic | `[--] [...]`, or a choice alternation when constrained |

Choice spellings containing notation punctuation or control characters are
backslash-escaped so they cannot change the meaning of the grammar.

#### Contract annotations

Every `ARGUMENTS` and `OPTIONS` entry ends with a parenthesized contract
annotation generated from the declaration. Clauses appear in a stable order so
generated pages stay diff-friendly:

```text
-n, --max-count MAX-COUNT
    Maximum matching records to write. (integer; optional; scalar; range: 1..10000; default: 100)

[SOURCES{0,4}]
    Structured log files to query. (file; optional; repeated; 0..4 values; unique; suffixes: .jsonl, .log)
```

The clause order is: kind, requiredness, cardinality, uniqueness, then each
constraint in the order choices, range, step, suffixes, schemes, default.
Absent constraints produce no clause.

| Clause | Forms |
| --- | --- |
| kind | `string`, `integer`, `decimal`, `file`, `folder (trailing separator)`, `path`, `hosted URL`, `choice` |
| requiredness | `required` or `optional` |
| cardinality | `scalar`, `repeated`, or for bounded repeated positionals `repeated; min..max values` |
| uniqueness | `unique` when exact duplicates are rejected |
| choices | `choices: line, timestamp, severity` using exact command-line spellings |
| range | `range: 1..10000`, with `unbounded` for an open end |
| step | `step: 0.05` |
| suffixes | `suffixes: .jsonl, .log` |
| schemes | `schemes: https` |
| default | `default: 100`; an empty-string default is quoted as `default: ""` |

:::note[Flags and intrinsic controls]

Flags follow the same shape but simpler: a boolean flag reads
`(boolean; optional; scalar; default: false)` and a count flag reads
`(count; optional; scalar; default: 0)`. Negatable flags display as
`--[no-]color` in their entry heading. Pattern constraints are validated by the
parser but do not appear in the annotation.

The intrinsic `-h, --help` and `-v, --version` entries carry no annotation;
they are parser controls, not declarations.

:::

#### OPTIONS subsection provenance

Entries are grouped into subsections by where their inputs were declared, so a
reader can tell command-local inputs from inherited and global ones:

| Subsection title | Contents |
| --- | --- |
| `Command options` / `Group options` | Flags and options declared at the page's own scope |
| `Inherited from <path>` | Ordinary inputs propagated from an ancestor group |
| `Command accessor options` | Dotted accessor leaves declared at the page's own scope |
| `Inherited accessor options from <path>` | Accessor leaves propagated from an ancestor |
| `Global accessor options` | Accessor leaves declared at the application root |
| `Option relationships` | Paired groups, selected groups, and conflicts |
| `Global options` | Root-declared flags and options, plus intrinsic help/version |

Subsections with no visible entries are omitted. Hidden inputs never appear; a
hidden accessor container suppresses its entire subtree. Hiding affects
display only — hidden inputs remain parseable.

#### Relationship entries

Paired groups, selected groups, and conflicts render as entries in the
`Option relationships` subsection, headed by the member spellings:

```text
--since, --until
    Time bounds for one bounded query. (optional; all members must be supplied together)
--json, --yaml, --csv
    Structured output destination. (optional; select at most one member)
--max-count, --stream
    Explicit occurrences cannot be supplied together.
```

A paired group reads `all members must be supplied together`; a single-selection
group reads `select at most one member`; a multi-selection group reads
`select one or more members`. Each is prefixed with `required` or `optional`
from the group's requiredness. The group's own description forms the entry
text. Conflicts render as the fixed sentence above and reject explicit
occurrences only — defaulted values do not conflict.

Exact macro-language spelling differs between the `man(7)` and `mdoc(7)`
formatters, but both derive the same structure, annotations, and prose from
the same metadata.
