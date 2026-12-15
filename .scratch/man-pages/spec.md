# Man page support

Status: draft

## Purpose

Generate high-quality manual pages from Mamba command trees while allowing applications to supply the reference documentation that cannot be inferred from declarations. Windows development must remain practical: exact generated output is covered by golden tests, while Pandoc provides local parse/render smoke tests.

## Resolved vocabulary

The canonical domain vocabulary is recorded in `CONTEXT.md`. Important distinctions:

- a **manual page** is a generated reference document, independent of source macro language
- a **manual section** is the numbered category (`1`, `5`, `7`) controlling the `manN` folder and filename suffix
- a **page section** is a heading inside a page, such as `NAME` or `OPTIONS`
- a **manual tree** is the installation-shaped output hierarchy
- a **derived manual page** comes from a command scope
- an **authored manual page** is supplied directly by the application
- `man(7)` and `mdoc(7)` are manual macro languages; `mandoc` is a renderer program, not the language

## Decisions so far

### Manual tree and page identity

- Generated output uses an installation-shaped manual tree.
- Manual-section folders are flat: `man1/rig-deploy.1`, not nested command-path folders.
- Command hierarchy is encoded in the manual page name: `rig remote add` becomes `rig-remote-add.1`.
- Command pages belong to manual section 1 by default.
- Sections 1, 5, and 7 must be representable from the start.
- Compression, `mandb` indexes, and package ownership remain downstream packaging concerns rather than formatter behavior.
- OS-specific destination selection is in scope for the optional generation command, even though package installation itself remains downstream.
- Generated-page identity is `(manual page name, manual section)`. The same name may exist in different manual sections, but not twice in the same section.
- Hyphenated page-name collisions are errors. For example, `rig foo-bar baz` and `rig foo bar-baz` both conventionally produce `rig-foo-bar-baz.1`; generation must reject that ambiguity rather than rename or overwrite silently.

### Page granularity and aliases

- Generate a root application page and leaf-command pages.
- Generate group pages only for useful groups rather than for every intermediate scope.
- Do not generate separate alias pages. Canonical pages mention accepted aliases, including deprecation where applicable.
- Leaf-command pages document aliases for every segment in their command path, including inherited group-scope aliases, without expanding every accepted full command spelling. For example, a page may state that `remote` may be spelled `r` and that `add` may be spelled `a`; it does not need to enumerate `rig r a` and every other combination.
- Alias documentation is rendered as a description paragraph after the short description and before the long description, using segment-qualified wording such as `Aliases: remote may be spelled r; add may be spelled a.`.

### Authored manual pages

- `authoredPages` is root-level metadata supplied through the executor or root registry rather than through individual commands.
- `AuthoredManualPage` requires a portable filename-safe page name, a `ManualSection`, and a meaningful short description. It may carry a long description, examples, environment variables, files, references, and additional sections. Exit statuses are command behavior and are not part of authored topic pages.
- Authored pages are independent topics: their metadata is scope-local to that page and does not inherit or propagate command-scope environment-variable or file documentation.
- Duplicate authored `(page name, manual section)` identities are invalid; the same page name may appear in different manual sections. Authored identities also collide with generated command-page identities, whether detected during registry validation or manual generation, and collisions are registry errors.
- Authored pages use `NAME` and `DESCRIPTION` followed by applicable `ENVIRONMENT`, `FILES`, `EXAMPLES`, additional sections, and `SEE ALSO` in the fixed page-section order. They do not receive command-specific `SYNOPSIS`, `ARGUMENTS`, `OPTIONS`, or automatic `EXIT STATUS` sections.
- The `man(7)` adapter writes authored pages to their declared manual-section folder and suffix, such as `man5/rig-config.5`, and uses that section in the `.TH` header.

### Metadata API direction

- Manual support should be an extension of Mamba's existing declarative command model.
- Applications supply documentation through unprefixed direct fields such as `examples`, `exitStatuses`, `environmentVariables`, `files`, `seeAlso`, and related fields rather than a nested manual-configuration object.
- `exitStatuses`, `examples`, `environmentVariables`, `files`, `seeAlso`, `additionalSections`, and root-level `authoredPages` are concrete direct fields. Typed additional-section content uses the sealed `DocumentationBlock` and `DocumentationInline` hierarchies.
- Documentation metadata is validated and retained by `CommandRegistry`, then copied into the immutable `RegistryRecord` integration snapshot so custom formatters can consume it without inspecting concrete command classes.
- `files` remains the author-facing constructor label, but commands retain it as `documentedFiles` because `files` is a common input-handle name in command subclasses. Registry snapshots may use the shorter `files` field because records are not extended by application command classes.
- The formatter seam follows the completion-integration model: a manual formatter receives the immutable `RegistryRecord` snapshot rather than mutable command instances or the full `CommandRegistry` structure.

### Metadata types and validation

- Documentation metadata uses typed direct fields, not plain string lists and not a nested manual-configuration object.
- Public entry types include `DocumentationExample`, `DocumentationExitStatus`, `DocumentationEnvironmentVariable`, `DocumentationFile`, `DocumentationReference`, `DocumentationSection`, typed `DocumentationBlock` and `DocumentationInline` content, and root-level `AuthoredManualPage`.
- The `Documentation...` naming reflects that the metadata is semantic documentation rather than `man(7)`-specific output configuration.
- Structural metadata is strict: invalid names, empty required text, duplicates, malformed references, and colliding page identities are registry errors.
- Lightweight prose markup remains forgiving: ambiguous or unclosed inline markup degrades to plain text rather than failing registry creation or generation.
- Documentation metadata uses selected inheritance: `environmentVariables` and `files` propagate from root or group scopes to descendant pages, while `examples`, `exitStatuses`, `seeAlso`, and `additionalSections` apply only to the scope where they are declared.
- Redeclaring an inherited environment-variable name or documented file path in a descendant scope is a registry error rather than an override; descendants must not duplicate inherited documentation entries.
- Executable command pages automatically document exit status `0` for successful completion and `1` for command-line parse/validation failure. Authors may replace either automatic entry by documenting the same status, or augment them with application-specific statuses. `EXIT STATUS` entries render in ascending numeric status order. Authored entries apply only to the scope where they are declared, so root, useful group, and leaf pages can each carry their own entries; only executable leaf pages receive the automatic entries.
- Typed semantic inline nodes are leaf-only initially; semantic roles do not nest inside one another.
- Semantic inline roles use a sealed class hierarchy with one precise type per role, so values carry only the data meaningful for that role and custom formatters can exhaustively pattern-match the closed vocabulary. The initial roles are plain text, emphasis, strong text, inline literal, hyperlink, manual-page reference, command invocation, flag, argument placeholder, path, and environment variable.
- Typed documentation blocks also use a sealed hierarchy. Implemented blocks are paragraphs containing ordered inlines, literal blocks preserving multiline text, and bullet or numbered lists. Typed list items contain one or more documentation blocks and may contain nested lists, even though lightweight string markup supports only flat lists. Numbered lists are semantic ordered lists: numbers are generated from one in authored order rather than authored as text. Cycles in mutable documentation lists are registry errors rather than recursive validation failures.
- Documented files need not exist, environment variables need not be set, hyperlinks need not be reachable, and manual references may point outside the application.

### Optional command factory

- Mamba does not itself gain a fixed built-in CLI command.
- Mamba provides an opt-in command implementation/preset that application authors may register in their own command trees, following the `CompletionCommand.preset` pattern.
- The application author chooses whether generation is exposed and can adapt delivery behavior where necessary.
- Generated-page representations and filesystem plumbing are implementation details, not concepts application users need to understand.

### Generation command interface

- The preset command's canonical name is `manual`; its preset alias is `manpages`.
- Users supply an explicit manual root through the named option `--output-root`.
- `--output-root` names the exact manual root, not a parent directory: `--output-root build/man` produces `build/man/man1/...`.
- Existing files at exact generated page paths require `--force` before replacement.
- `--force` never deletes unrelated or stale files, never replaces a destination file with a directory, and never overwrites directories.
- Generated output is prepared before touching the destination so formatting and validation failures do not partially write a manual tree.

### OS-aware destination selection

- When no destination is supplied, the optional generation command uses an OS-aware default rather than requiring every user to understand manual installation layout.
- An explicit destination is a manual root: the directory directly containing `man1`, `man5`, and `man7`. It is authoritative and receives no silent fallback.
- Linux and macOS prefer prefix-derived installation: when the executable is `<prefix>/bin/<app>`, the target is `<prefix>/share/man`.
- Linux falls back to `${XDG_DATA_HOME:-$HOME/.local/share}/man`; macOS falls back to `$HOME/.local/share/man`.
- If an inferred Unix installation location is not writable, generation falls back to the user-local root with a warning that discovery through `man` may depend on `PATH` or `MANPATH`.
- Windows prefers `<directory-containing-the-executable>\man` when writable and otherwise falls back to `%LOCALAPPDATA%\<App>\man`.
- `%APPDATA%` is not used by default because static manuals should not roam. `%LOCALAPPDATA%\Programs\<App>` is appropriate only when it is the real installation root, not as an invented generic destination.
- Native Windows has no standard manual installation root, search path, database, or built-in `man` reader. MSYS2, Cygwin, Pandoc, `man`, `groff`, `mandoc`, and WSL are optional integrations and never generation requirements.
- Index refresh with `mandb`/`makewhatis` is best-effort integration, not generation behavior; direct page display generally does not require a fresh index.

Research details and citations are in `.scratch/man-pages/os-install-locations.md`.

### Macro languages and semantic representation

- Both traditional `man(7)` and semantic `mdoc(7)` output are desired eventually.
- Traditional `man(7)` is the first built-in output adapter because it lowers implementation risk while the semantic model remains `mdoc`-ready.
- The durable representation should be a semantic documentation model, with macro-language output behind formatter adapters.
- `mdoc` is attractive because it maps naturally to Mamba's registry: flags, arguments, paths, environment variables, command names, cross-references, and exit statuses all have semantic macros.
- `man(7)` remains important because it is traditional and widely familiar in Linux documentation.
- Raw roff is not supported. Advanced content must be represented semantically rather than embedded as opaque roff fragments.

### Documentation content model

- Documentation uses a semantic block/inline representation rather than target-specific markup.
- Authoring is hybrid: ordinary prose is written as lightweight markup strings, while advanced sections may use typed semantic documentation blocks and inlines.
- Initial lightweight markup supports paragraphs, flat bullet and numbered lists, indented or fenced literal blocks (fence info strings are ignored), `*emphasis*`, `**strong**`, `` `literal` ``, and `[label](uri)` hyperlinks. `DocumentationSection(title, body)` remains the forgiving lightweight-prose constructor. Emphasis, strong text, and inline literals use portable font escapes; hyperlinks degrade to `label <uri>` prose; ambiguous or unsupported inline markup remains plain text.
- Long descriptions are the first existing prose field generalized onto the lightweight-prose path. Manual pages interpret the same lightweight markup in root, command, useful-group, and authored-page long descriptions. Authors need no API migration because the field remains a string and existing plain prose remains valid; because lightweight markup source stays readable as plain text, help and completion output may continue to display that source until those renderers have their own semantic rendering or stripping. Parallel typed long-description fields are deliberately not introduced: advanced typed content belongs in additional sections, and duplicate plain/typed description pairs would expand the authoring interface without adding leverage. Short descriptions remain plain concise text.
- Manual-only metadata descriptions adopt lightweight markup without API migration. Exit-status, environment-variable, and file descriptions use the inline vocabulary because they appear inside tagged entries. Example descriptions use the full block vocabulary because they are explanatory prose after a literal example.
- Input descriptions adopt the same inline lightweight markup in manual pages without API migration. Positional, trailing-input, named-input, accessor-leaf, and option-group descriptions are interpreted as inline prose; generated contract annotations and relationship summaries remain plain generated text outside the authored markup. Help and completion output may continue to display readable markup source until those renderers have their own semantic rendering or stripping.
- `DocumentationSection.blocks(title, blocks)` is the precise typed constructor for advanced content. Semantic paragraphs concatenate ordered inline nodes exactly—separating whitespace belongs in neighboring plain-text roles—and literal blocks use the same indented no-fill rendering as example literals. In `man(7)`, typed lists use `.IP` item markers, `.sp` between multiple blocks in one item, and balanced `.RS`/`.RE` indentation for nested lists. The semantic inline model includes CLI-specific roles from the start: command, flag, argument placeholder, path, and environment variable. String markup does not need syntax for every role; generated content and typed blocks can use them.
- Tables are deferred. The model should not prevent a future table block, but tables are not promised or implemented initially.
- Unsupported or ambiguous inline markup degrades to plain text rather than failing generation.

### Generated page structure

- Leaf pages are self-contained: they document all visible inputs accepted at that command scope.
- `DESCRIPTION` renders the concise short description and generated alias/default-path explanations as plain prose first, then renders the scope's long description as lightweight markup. This applies consistently to root, executable-leaf, useful-group, and authored-topic pages.
- Inputs are grouped in scoped subsections inside the conventional `OPTIONS` page section rather than flattened without provenance or split into nonstandard top-level sections. Initial groups distinguish command inputs, inputs inherited from specific ancestor scopes, accessor inputs, and global/framework inputs.
- `RegistryRecord` carries ordered `inputScopes` from the application root toward each command scope. Scope paths are canonical and root-relative; compatible overrides remain in the original propagated scope while exposing their effective metadata, rather than being duplicated as independent local inputs. `RegistryCommand` also carries its group/leaf kind and a `propagatesInputs` fact so integrations do not need to infer propagation by comparing descendant snapshots; manually supplied propagated metadata in the existing `persistentFlags` or `persistentOptions` record fields implies that fact unless explicitly overridden.
- The initial `man(7)` `OPTIONS` renderer uses `Command options` (`Group options` on group pages), `Inherited from <path>`, provenance-qualified accessor subsections such as `Command accessor options` and `Global accessor options`, and `Global options`. Hidden inputs are omitted, accessor trees are flattened to dotted leaf spellings without discarding scope provenance, hidden accessor containers suppress their subtrees, and automatic `--help`/`--version` controls appear under global options.
- Ordinary inherited subsections render from the nearest ancestor outward after command-local inputs, while the underlying registry snapshot remains ordered root-to-command.
- Input entries carry compact contract annotations using Mamba's established help vocabulary: value kind, requiredness, cardinality, uniqueness, exact choices, numeric bounds/steps, file suffixes, URL schemes, and defaults. These annotations appear in `ARGUMENTS` and scoped `OPTIONS` entries. Authored input descriptions use lightweight inline markup, while the generated annotations remain plain text. Automatic `--help`/`--version` parser controls omit repetitive contract annotations because they are universal controls rather than application declarations. Regular-expression patterns remain validation implementation detail rather than opaque generated prose.
- Paired, selected, and conflicting named inputs are summarized in an `Option relationships` subsection inside `OPTIONS`. Authored option-group descriptions use lightweight inline markup, while generated relationship summaries remain plain text. Hidden members suppress incomplete group documentation, hidden conflict endpoints suppress individual conflict entries, and conflict documentation is limited to explicitly supplied occurrences.
- Executable leaf-command pages automatically render an `EXIT STATUS` section with status `0` for successful completion and status `1` for command-line parsing or validation failure. Root overview pages do not receive these entries merely because an application exists; group and authored topic pages do not receive them either. Authored entries replace same-numbered automatic entries or augment them, and all entries render in ascending numeric order. Entry descriptions use lightweight inline markup.
- `ENVIRONMENT` renders effective environment-variable documentation in root-to-command scope order as tagged bold variable entries. Registry snapshots keep `environmentVariables` scope-local; formatters accumulate root and group entries while traversing descendants. Nonempty scope-local entries make a group page useful, while inherited entries alone do not. Entry descriptions use lightweight inline markup.
- `FILES` renders effective file documentation in root-to-command scope order as tagged bold path entries. Registry snapshots keep `files` scope-local; formatters accumulate root and group entries while traversing descendants. Nonempty scope-local entries make a group page useful, while inherited entries alone do not. Documented paths are reference documentation and need not exist. Paths are roff-escaped and whitespace-containing macro arguments are quoted. Entry descriptions use lightweight inline markup.
- `EXAMPLES` renders scope-local authored examples as indented no-fill literal blocks using portable `.RS 4`/`.nf`/`.fi`/`.RE` structure. Optional explanatory prose follows its literal block and uses lightweight markup. Multiline literal content and leading whitespace are preserved, with roff control input escaped.
- Additional authored sections render scope-local content in authored order after `EXAMPLES` and before `SEE ALSO`. Titles are meaningful single-line text and exact title spellings are unique within one page; titles duplicating generated top-level page headings are reserved regardless of letter case or surrounding whitespace, and whitespace-containing titles are quoted as macro arguments. Additional sections do not propagate to descendants, and nonempty scope-local values make a group page useful.
- `SEE ALSO` renders scope-local references in authored order as the final section. Manual-page references use conventional bold/roman `name(section)` forms; URI references render as plain prose, prefixed by their optional label. References do not propagate to descendants.
- Positionals use `ARGUMENTS`; they are not inherited across command scopes.
- Initial positional synopsis rendering uses uppercase placeholder names, exact choice alternatives as `(one|other)`, finite repetition as `NAME{minimum,maximum}`, discretionary forms in square brackets, and trailing values as `[--] [...]` or `[--] [(one|other)]`.
- Because Mamba always accepts trailing strings after `--`, even without a `Variadic` validator, generated pages document that universal trailing form; declared validators refine its value shape and description.
- Named inputs render before positionals and trailing values. Ordinary flags render first, ordinary and grouped value options second, and accessor leaves third. Within the flag, option, and accessor categories, inputs follow provenance order: command-local inputs, inherited inputs from the nearest ancestor outward, then global inputs. Snapshots without scope metadata retain their flat declaration order.
- Hidden named inputs and hidden accessor subtrees do not appear in `SYNOPSIS`. Optional named inputs are bracketed; required options and required accessor leaves are unbracketed. Count flags render as repeatable `(--name)+` forms, negatable Boolean flags as `--name|--no-name`, and repeatable options as `(--name VALUE)+`.
- Paired options render as one all-or-none composite, such as `[--user USER --password PASSWORD]`; required pairs omit the outer brackets. Selected options render as alternatives. Single-selection groups use `(--one VALUE|--other VALUE)`, while multi-selection groups use exact finite cardinality such as `(--host HOST|--port PORT){1,2}` because scalar members cannot themselves repeat. Required selected groups omit the outer brackets.
- Accessor leaves use their full dotted spelling in `SYNOPSIS`, depth-first in declaration order. Required accessor leaves are unbracketed because the parser requires them whenever the accessor tree is applicable.
- Choice alternatives containing notation punctuation (`|`, parentheses, brackets, braces, comma, or `+`) or control characters are visibly escaped in synopsis/argument labels, and whitespace-containing macro arguments are quoted so valid custom spellings cannot corrupt `man(7)` output.
- Page sections use a fixed default order. Applications that need a different arrangement can supply a custom formatter rather than configuring placement for every section.
- The default order is `NAME`, `SYNOPSIS`, `DESCRIPTION`, `COMMANDS` when a group page has one, `ARGUMENTS`, `OPTIONS`, `EXIT STATUS`, `ENVIRONMENT`, `FILES`, `EXAMPLES`, additional authored sections in authored order, and `SEE ALSO` last.

### Publication metadata ownership

- Publication metadata is split by ownership.
- The application version is application identity: `Executor` supplies it and the root `CommandRegistry` may carry it for formatters.
- Date, source override, and manual title are rendering/publication configuration: they belong to the formatter instance or generation operation, not the command registry.
- Formatter defaults derive source text from the application name and version where possible.
- The current date is not invented automatically, because generated pages should remain deterministic.

### Implementation boundaries

- The first implementation does not expose a separate public artifact-writer abstraction. The optional command owns ordinary filesystem delivery; applications needing unusual delivery can call the formatter directly and write the returned generated pages themselves.
- The first `man(7)` adapter uses a conservative portable macro subset. Alternating-font macros such as `.BI` receive explicit leading spaces inside quoted value arguments because adjacent macro arguments concatenate without whitespace. Golden tests own exact bytes, while Pandoc parsing and plain-text spot checks are smoke tests rather than proof of every renderer's behavior.
- Output capabilities are constrained by the semantic documentation model, not by arbitrary roff syntax.

### Testing direction

- Golden tests own exact generated bytes.
- Pandoc is the local Windows smoke-test renderer/parser.
- Pandoc validation is not authoritative for every renderer, but it is sufficient to catch malformed output during Windows development.
- CI can provide stronger renderer validation later.

## Important notes on `mdoc`

`mdoc` is a semantic roff macro language for writing manual pages. It is not the `mandoc` program. A manual page written in `mdoc` is still a man page, uses the same `.1`-style filename suffix, and installs into the same `manN` folder structure.

Unlike traditional `man(7)`, which mostly encodes presentation such as bold and italic text, `mdoc` encodes meaning through macros such as:

- `.Nm` for command names
- `.Fl` for flags
- `.Ar` for argument placeholders
- `.Cm` for command modifiers or literals
- `.Op` for optional syntax
- `.Ev` for environment variables
- `.Pa` for filesystem paths
- `.Xr` for manual-page cross-references
- `.Ex` for standard exit-status text

This is closely aligned with Mamba's typed command registry and is the reason both macro languages should be output targets behind a semantic documentation model.

## Candidate public metadata API

The first direct-field set is expected to be small:

- `examples`
- `exitStatuses`
- `environmentVariables`
- `files`
- `seeAlso`
- `additionalSections`
- `authoredPages` on the root/executor rather than individual commands

Fields such as notes, bug-reporting text, authors, copyright, and other specialized sections are intentionally omitted initially because `additionalSections` can represent them.

Candidate type shapes, not final implementation syntax:

```dart
DocumentationExample(
  literal: 'rig deploy production --format json',
  description: 'Deploy production and emit JSON.',
)

DocumentationExitStatus(0, 'Deployment succeeded.')

DocumentationEnvironmentVariable(
  'RIG_TOKEN',
  'Deployment token used when --token is omitted.',
)

DocumentationFile(
  '~/.config/rig/config.yaml',
  'User configuration file.',
)

DocumentationReference.manualPage(
  'rig-config',
  ManualSection.fileFormats,
)

DocumentationReference.uri(
  'https://example.com/rig/deploy',
  label: 'Deployment guide',
)

DocumentationSection(
  'AUTHENTICATION',
  'Use `--token` or the `RIG_TOKEN` environment variable.',
)

DocumentationSection.blocks('AUTHENTICATION', [
  DocumentationBlock.paragraph([
    DocumentationInline.text('Use '),
    DocumentationInline.flag('--token'),
    DocumentationInline.text(' or '),
    DocumentationInline.environmentVariable('RIG_TOKEN'),
    DocumentationInline.text('.'),
  ]),
  DocumentationBlock.literal('rig deploy --token secret'),
])
```

`ManualSection` initially represents user commands (1), file formats (5), and miscellaneous topics (7).

`AuthoredManualPage` requires at least a portable page name, manual section, and short description. It may also carry long description, examples, environment variables, files, references, and additional sections. Exit statuses are command behavior and are not part of authored topic pages.

Implemented strict validation rules:

- required strings must be nonempty after trimming surrounding whitespace; original meaningful content is otherwise retained. Optional prose such as an authored page long description must also be meaningful when supplied
- exit statuses are integers from 0 through 255 and unique within one page
- example literals are meaningful required strings and exact literal spellings are unique within one command scope; optional example descriptions must be meaningful when supplied
- environment-variable names use portable shell syntax (`[A-Za-z_][A-Za-z0-9_]*`) and are unique within the inherited effective set; descriptions must be meaningful
- documented file paths are nonempty single-line strings and exact path spellings are unique within the inherited effective set; descriptions must be meaningful
- manual-page references have portable page names and valid manual sections
- URI references are absolute URIs with a scheme and optional meaningful single-line labels; no network reachability check occurs. Exact manual-page `(name, section)` pairs or URI spellings are unique within one command scope
- additional section titles are meaningful single-line strings and exact title spellings are unique within one page; titles duplicating generated top-level page headings are reserved regardless of letter case or surrounding whitespace, line-breaking control whitespace is rejected, lightweight section bodies must be meaningful lightweight markup, and typed sections must contain at least one block
- typed paragraphs must contain inline content; inline text roles must be meaningful single-line strings; hyperlink URIs must be absolute and whitespace-free; manual-page inline names must be portable page names; environment-variable inline names must use portable shell syntax; typed literal blocks must be meaningful; typed lists and list items must be nonempty; and typed documentation blocks must not form cycles
- authored page names are portable filename-safe manual page names without path separators
- page identity collisions, including command-path hyphenation collisions, are registry errors
- redeclaring inherited environment-variable names or exact documented file path spellings in a descendant is a registry error
- documented files need not exist, environment variables need not be set, and references need not resolve locally

## Group-page rule

A group page is useful when at least one of these is true:

- the group has a `longDescription`
- the group declares inputs propagated to descendants
- the group has a default child path

Nonempty `exitStatuses`, `examples`, `environmentVariables`, `files`, `seeAlso`, or `additionalSections` also make a group page useful. As the remaining typed documentation fields are added, their nonempty scope-local values will become usefulness criteria as well.

Useful group pages are generated in addition to leaf-command pages; purely organizational groups do not receive pages. A group page uses optional `[COMMAND] [ARGS...]` synopsis forms after applicable named inputs, omits leaf-specific `ARGUMENTS` and automatic `EXIT STATUS` sections, labels its own input subsection `Group options`, and contains a `COMMANDS` section listing immediate child commands with their aliases and short descriptions. A default child path is documented as a generated description paragraph such as `Default command path: add.` Child argument contracts remain documented on the self-contained leaf pages.

### Initial `mdoc(7)` adapter subset

- The first public `mdoc` adapter is a deliberately small semantic tracer, not feature-parity with the mature `man(7)` adapter. It exists to establish the adapter seam and validate the core macro mapping before deeper formatter refactoring.
- The subset emits the required prologue (`Dd`, `Dt`, `Os`), `NAME`, a simple command-path `SYNOPSIS`, `DESCRIPTION`, `ARGUMENTS`, scoped `OPTIONS` subsections, useful-group `COMMANDS` child summaries, `EXIT STATUS`, `ENVIRONMENT`, `FILES`, `EXAMPLES`, additional authored sections, and `SEE ALSO`. Typed paragraphs, literal blocks, and flat lists lower to simple display/list macros. The synopsis lists visible flattened named inputs (including accessor leaves), automatic control flags, positional placeholders, and trailing-argument placeholders; required value options are not wrapped as optional. Useful group synopsis forms include optional command and trailing-argument placeholders.
- `OPTIONS` uses `.Ss` subsections with the same provenance taxonomy as the `man(7)` adapter: command/group inputs, nearest-first inherited inputs, provenance-qualified accessor inputs, and global inputs. Hidden inputs are omitted and automatic `--help`/`--version` controls retain their short spellings in entries. Both adapters share the same registry-input partitioning, scopeless-fallback ordering, and accessor-leaf flattening implementation rather than maintaining independent interpretations of scope provenance.
- Lightweight inline markup is parsed once into the shared semantic inline representation rather than separately by each adapter. The `mdoc` adapter lowers emphasis to `Em`, strong text to `Sy`, inline literals to `Li`, commands to `Cm`, flags to `Fl`, argument placeholders to `Ar`, paths to `Pa`, environment variables to `Ev`, hyperlinks to `Lk`, and manual-page references to `Xr`. Authored input and metadata descriptions use that pipeline, while generated contract annotations remain plain text appended after the authored inline stream. Punctuation immediately following a semantic role is passed as trailing macro punctuation so it can render tightly. Macro arguments that exactly spell callable `mdoc` macros or single-character delimiters are zero-width-space guarded so authored text cannot be reinterpreted as macro syntax.
- The initial semantic macro mapping also uses `Nm` for command names and `Cm` for command-path modifiers and child command names. Complex Mamba input notation is simplified in the synopsis, while input contract details remain plain text inside entries rather than being dropped.
- Lightweight block markup is parsed once into the shared semantic block representation rather than separately by each adapter. Paragraphs, flat bullet and numbered lists, and indented or fenced literal blocks lower to `DocumentationBlock` values; every lightweight list item is a single paragraph of inline content because the string syntax has no multi-line item continuation. Numbered lists adopt the semantic model's numbering — items number from one in authored order rather than preserving the literal numerals written in the source — so `man(7)` output normalizes non-sequential authored numerals the same way typed numbered lists do. The mature adapter's lightweight-prose path now lowers through the same semantic-block rendering as typed additional sections instead of maintaining a parallel renderer.
- The `mdoc` adapter re-serializes that block structure instead of flattening it: bullet and numbered lists become `.Bl -bullet` and `.Bl -enum` lists with `.It` entries, and literal blocks become `.Bd -literal -offset indent` displays. This applies consistently to long descriptions, additional-section bodies, and example descriptions.
- Adjacent semantic inline roles compose onto single macro lines so exact concatenation survives: inline streams split into lines only at whitespace boundaries, where filling re-inserts exactly one space, while each maximal run of adjacent roles is joined with `Ns` and leading plain text is embedded with `No`, the composition documented in mdoc(7). Consecutive plain-text roles merge exactly before splitting because no line break can fall inside them. Text embedded in macro lines is guarded word by word against callable macro names and single-character delimiters, the same rule macro arguments already follow.
- Nested typed lists render as nested `Bl` displays, which mdoc documents as supported within list items and displays. Paragraph breaks follow the mandoc lint rule: no `Pp` is emitted immediately before a list or display anywhere block content joins — item blocks, additional-section bodies, long descriptions, examples, and prose parts — because non-compact lists and displays assert vertical space of their own and mandoc skips the redundant macro; transitions onto plain paragraphs keep their `Pp` break.
- Without a supplied date, the adapter emits the conventional deterministic `$Mdocdate$` placeholder rather than inventing a date. A supplied date is rendered verbatim, consistent with the existing formatter's publication-metadata ownership. Publication metadata must be single-line so it cannot escape the prologue macros.
- A real `mandoc` lint gate now runs in CI and on machines where mandoc is installed: every generated page is written to a temporary file, linted with `mandoc -T lint`, and the test expects no messages. Cross-reference warnings of the form `referenced manual not found` are filtered because they resolve against the system manual database, which cannot know the pages an application ships until it is installed — that is environmental, not a defect in generated output. The gate skips cleanly on machines without mandoc.
- Lint conformance fixed three output defects the probe surfaced. First, the `Nd` line is a fragment without sentence punctuation: a single trailing full stop is dropped from the one-line description, since mandoc style flags a trailing delimiter there. Second, sections follow the conventional mdoc order, with `EXIT STATUS` after `ENVIRONMENT` and `FILES` rather than before them. Third, paragraph-break placement around lists and displays was already addressed by the shared block-joining rule. After those fixes mandoc reports zero unfiltered findings for the full generated page set, which empirically answers the open typography questions: the current synopsis line structure needs no `Bk -words` keeping, and complex input notation as lowered does not trip lint.

- Generated input-contract annotations are computed once in a shared module rather than per adapter: the value-kind labels, requirement/cardinality/uniqueness clauses, constraint clauses in stable order, default display, and flag contracts are identical content in both targets, differing only in whether the clauses join into one parenthetical. Exit-status entry assembly — automatic success and usage-failure statuses merged under authored entries and sorted numerically — is shared the same way. The OPTIONS subsection skeleton is also shared policy: both adapters iterate one provenance-ordered section plan covering command or group inputs, inherited inputs nearest first, then command, inherited, and global accessor sections, rendering entries in their own macro syntax and skipping sections whose visible entries are empty.

- Terminal integrations give the same inline markup semantic treatment rather than displaying readable markup source: help output renders emphasis as italic, strong text as bold, and literals in the bright palette color, with hyperlinks spelled out as `label (uri)` because terminals cannot carry link targets in plain text; shell completion strips markup to visible plain text since completion metadata cannot be styled. Stripping happens at shared chokepoints (the plain-text rendering helper shared by zsh, fish, bash, PowerShell, and Carapace converters) rather than at every call site, and generated contract annotations remain plain generated text exactly as in the manual adapters.

## Remaining deferred items

- None in the manual-page pipeline: the adapters now share the input-contract annotation clauses, exit-status assembly, and the OPTIONS provenance-section plan, so the remaining code in each adapter is target-specific rendering.

## Open design questions

None currently; the terminal-rendering question was resolved by giving help semantic terminal styles and completion plain-text stripping.

## Next design step

The mandoc-lint assessment is complete: zero unfiltered findings, so no `Bk -words` or synopsis restructuring is needed. The remaining roadmap item is deciding whether the `man(7)` adapter should share more of the semantic lowering pipeline, or whether the mdoc series is done and attention moves to the open terminal-help/completion markup question.
