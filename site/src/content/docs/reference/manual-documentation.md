---
title: Manual documentation
description: Declare examples, statuses, files, references, sections, and authored manual pages
---

Manual documentation metadata is command-authored data consumed by manual
generation. It is separate from ordinary short and long help descriptions,
although long descriptions can use the same lightweight markup.

This page defines declaration syntax and validation. Rendering, propagation,
and generated page layout are defined by the
[manual generation reference](/reference/manual-generation/).

## Declaration scopes

`Executor` accepts metadata for the application root:

- `exitStatuses`
- `examples`
- `environmentVariables`
- `files`
- `seeAlso`
- `additionalSections`
- `authoredPages`

`Command` accepts metadata for one command scope:

- `exitStatuses`
- `examples`
- `environmentVariables`
- `files`
- `seeAlso`
- `additionalSections`

Only the application root accepts `authoredPages`. In a command constructor,
the parameter is named `files`; the retained property is `documentedFiles` so
command classes can still use `files` as an input declaration name.

```dart
final class DeployCommand extends Command {
  new()
    : super(
        exitStatuses: const [
          DocumentationExitStatus(64, 'The deployment plan is invalid.'),
        ],
        examples: const [
          DocumentationExample(
            literal: 'my-cli deploy production --dry-run',
            description: 'Preview a production deployment.',
          ),
        ],
        environmentVariables: const [
          DocumentationEnvironmentVariable(
            'MY_CLI_TOKEN',
            'Authentication token used by deployment commands.',
          ),
        ],
        files: const [
          DocumentationFile(
            'deploy.toml',
            'Deployment defaults read before command-line input.',
          ),
        ],
      );

  @override
  String get name => 'deploy';

  @override
  String get shortDescription => 'Deploy the application.';

  @override
  String run(ValueOf valueOf, List<String> args) => 'Deploying.';
}
```

## Scope and propagation

Environment-variable and file documentation propagate cumulatively to
descendant command pages. A descendant cannot redeclare an inherited variable
name or file path.

Examples, exit statuses, references, and additional sections are scope-local:
they appear only on the page for the root, group, or leaf where they are
declared. They do not propagate to descendants.

Executable leaf pages automatically document status `0` for success and status
`1` for parsing or validation failure. An authored status `0` or `1` replaces
the corresponding automatic text; other authored statuses augment it.

## Exit statuses

`DocumentationExitStatus(status, description)` records one process status.
Statuses must be in the portable range 0–255, unique at their declaring scope,
and have meaningful descriptions.

```dart
const statuses = [
  DocumentationExitStatus(2, 'The requested resource does not exist.'),
  DocumentationExitStatus(64, 'The command line or configuration is invalid.'),
];
```

## Examples

`DocumentationExample` records a literal invocation or configuration excerpt
plus optional explanatory prose:

```dart
const examples = [
  DocumentationExample(
    literal: 'my-cli deploy production --dry-run',
    description: 'Preview deployment without performing effects.',
  ),
];
```

The literal must be meaningful and unique at its declaring scope. A supplied
description must be meaningful. Examples do not need to be executable by the
documentation checker; they are user-facing documentation text.

## Environment variables and files

`DocumentationEnvironmentVariable(name, description)` documents a portable
shell variable name. Names must match `^[A-Za-z_][A-Za-z0-9_]*$`.

`DocumentationFile(path, description)` documents one meaningful single-line
path. The file does not need to exist; the entry explains how the command uses
that path.

Names and paths must be unique within their inherited effective documentation
set.

## References

`DocumentationReference` is a sealed type with two forms:

| Factory | Meaning |
| --- | --- |
| `DocumentationReference.manualPage(name, section)` | References another manual page by portable name and `ManualSection`. |
| `DocumentationReference.uri(uri, label: ...)` | References an absolute URI, optionally with single-line label text. |

A portable manual page name starts with an ASCII letter or digit and then
contains only ASCII letters, digits, `.`, `_`, or `-`. URI references must be
absolute and contain no whitespace. Duplicate references at one scope are
registry errors.

```dart
const references = [
  DocumentationReference.manualPage(
    'my-cli-config',
    ManualSection.fileFormats,
  ),
  DocumentationReference.uri(
    'https://example.com/my-cli/guide',
    label: 'My CLI guide',
  ),
];
```

## Additional sections

`DocumentationSection` adds an authored headed section to the current manual
page. Section titles must be meaningful single-line text and unique at their
scope. Titles matching generated sections are reserved: `NAME`, `SYNOPSIS`,
`DESCRIPTION`, `COMMANDS`, `ARGUMENTS`, `OPTIONS`, `EXIT STATUS`,
`ENVIRONMENT`, `FILES`, `EXAMPLES`, and `SEE ALSO`.

Pass `additionalSections` to a command constructor through `super(...)` to
place sections on that command's page:

```dart
final class AuditCommand extends Command {
  AuditCommand()
    : super(
        additionalSections: const [
          DocumentationSection(
            'RETENTION',
            'Audit records are retained for ninety days.',
          ),
        ],
      );

  @override
  String get name => 'audit';

  @override
  String get shortDescription => 'Inspect audit records.';

  @override
  String run(ValueOf valueOf, List<String> args) => 'Auditing.';
}
```

Pass `additionalSections` to the `Executor(...)` constructor to place sections
on the root application page:

```dart
final sectionedExecutor = Executor(
  'my-cli',
  'Manage application resources.',
  '1.0.0',
  [AuditCommand()],
  additionalSections: const [
    DocumentationSection(
      'CONFIGURATION FILES',
      'Configuration files are discovered near the executable first.',
    ),
  ],
);
```

Sections are scope-local: a section declared on a command appears only on
that command's page and never propagates to descendants. On each page,
authored sections render after `EXAMPLES` and before `SEE ALSO`, in their
declared order.

### Lightweight sections

The unnamed constructor accepts lightweight markup:

```dart
const processingSection = DocumentationSection(
  'PROCESSING MODEL',
  'Input is read once, then validation runs before effects.\n\n'
  '- Parse input records.\n'
  '- Validate declarations.\n'
  '- Perform the requested effect.',
);
```

Lightweight markup supports:

- blank-line-separated paragraphs;
- flat `-` bullet lists;
- flat `1.` numbered lists;
- indented or triple-backtick literal blocks;
- `*emphasis*` and `**strong**`;
- `` `literal` `` inline text;
- `[label](uri)` hyperlinks.

Ambiguous or unsupported markup remains plain text. Long descriptions,
descriptions on metadata entries, and lightweight sections use this same
vocabulary.

### Typed sections

`DocumentationSection.blocks` supplies semantic blocks explicitly:

```dart
final storageSection = DocumentationSection.blocks(
  'STORAGE',
  const [
    DocumentationBlock.paragraph([
      DocumentationInline.text('State is written to '),
      DocumentationInline.path('.my-cli/state.json'),
      DocumentationInline.text(' after validation.'),
    ]),
    DocumentationBlock.bulletList([
      DocumentationListItem([
        DocumentationBlock.paragraph([
          DocumentationInline.strong('Writes are atomic.'),
        ]),
      ]),
    ]),
  ],
);
```

Typed paragraphs concatenate inline roles exactly. Include whitespace in
neighboring plain-text roles where prose requires it.

## Documentation blocks

`DocumentationBlock` has four forms:

| Factory | Meaning |
| --- | --- |
| `DocumentationBlock.paragraph(inlines)` | A paragraph composed of inline roles. |
| `DocumentationBlock.literal(text)` | A preformatted literal block. |
| `DocumentationBlock.bulletList(items)` | An unordered list. |
| `DocumentationBlock.numberedList(items)` | An ordered list, numbered from one in authored order. |

A list must contain at least one `DocumentationListItem`, and every item must
contain at least one block. Items may contain multiple blocks and nested lists.
The block graph must not form a cycle.

## Documentation inline roles

`DocumentationInline` roles are leaf values; they do not nest inside one
another.

| Factory | Meaning |
| --- | --- |
| `DocumentationInline.text(text)` | Plain prose. |
| `DocumentationInline.emphasis(text)` | Emphasized prose. |
| `DocumentationInline.strong(text)` | Strongly emphasized prose. |
| `DocumentationInline.literal(text)` | Inline literal syntax or value text. |
| `DocumentationInline.hyperlink(label, uri)` | Hyperlink label and absolute target. |
| `DocumentationInline.manualPage(name, section)` | Manual-page reference. |
| `DocumentationInline.command(name)` | Command or command-path spelling. |
| `DocumentationInline.flag(spelling)` | Flag or option spelling. |
| `DocumentationInline.argument(placeholder)` | Argument placeholder. |
| `DocumentationInline.path(path)` | Filesystem path. |
| `DocumentationInline.environmentVariable(name)` | Portable environment-variable name. |

Inline text must be meaningful single-line text. Hyperlink targets must be
absolute URIs. Manual-page inline names use the same portable page-name rule
as manual-page references.

## Authored manual pages

`AuthoredManualPage` describes a non-command topic such as a file format or
overview. Page identity is the `(name, section)` pair. Supported sections are:

| Enum value | Section | Conventional use |
| --- | --- | --- |
| `ManualSection.userCommands` | 1 | User commands |
| `ManualSection.fileFormats` | 5 | File formats and configuration files |
| `ManualSection.miscellaneous` | 7 | Overview and miscellaneous topics |

```dart
final executor = Executor(
  'my-cli',
  'Manage application resources.',
  '1.0.0',
  [],
  authoredPages: const [
    AuthoredManualPage(
      name: 'my-cli-config',
      section: ManualSection.fileFormats,
      shortDescription: 'Configuration file format.',
      longDescription: 'Configuration is a small TOML document.',
      examples: [
        DocumentationExample(
          literal: 'io.encoding = "utf8"',
          description: 'Select UTF-8 input decoding.',
        ),
      ],
    ),
  ],
  manualCommand: ManualCommand.preset(),
);
```

Authored page names must be portable manual page names. Their descriptions and
nested metadata follow the same validation rules as command-scope metadata.
Duplicate `(name, section)` identities are registry errors. Collisions with
generated manual-page identities are also registry errors.

## Validation boundary

Constructors retain metadata directly. Registry construction validates it when
an executor is constructed. Invalid names, empty prose, duplicate entries,
reserved section titles, invalid URIs, cyclic documentation blocks, and illegal
statuses are registry errors rather than invocation-time failures.
