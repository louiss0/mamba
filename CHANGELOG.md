# Changelog

## Unreleased

### Breaking

- Remove the public manual-formatter API. `ManPageFormatter`,
  `MambaManPageFormatter`, `MambaMdocPageFormatter`, `GeneratedManualPage`,
  and the `formatter` constructor parameters are gone; mamba owns manual-page
  formatting end to end. The generated `manual` command now accepts
  `--format man|mdoc`, defaulting to `mdoc` on macOS and `man` elsewhere.
  Publication metadata moves to `ManualCommand` constructor parameters `date`,
  `source`, and `manualTitle`.
- Replace Clix with Trelis as the terminal prompting toolkit. Remove the Clix
  dependency and all `ClixInput`, `ClixSelector`, `ClixDirectoryPicker`,
  `ClixSpinnerWork`, `CliIO`, and `CliTheme` exports/adapters without
  compatibility aliases. `package:mamba/mamba.dart` now exposes a curated Trelis
  API: structural themes, prompt outcomes and handles, choices, I/O recipes,
  interaction preferences, feedback controls, and color customization types.
- Generated prompt, selector, picker, and indicator components are native
  Trelis wrappers. Their constructors accept `StructuralTheme? theme` and use
  `mambaTerminalTheme()` by default, so they are no longer `const`. Prompt,
  selector, and picker `render` methods return
  `Future<PromptResult<...>>` instead of bare or nullable values;
  selector components accept `List<Choice<T>>` and picker components expose
  `String? base`. Indicators use `theme.spinner(label).start()` and the
  spinner's `run` lifecycle.
- Project setup confirmations are private Trelis confirmations inside
  `CreateProjectCommand`. Only `Accepted<bool>` supplies an install/Git answer;
  cancellation, interruption, input end, and unavailability abort with
  `MambaException`. The public install/Git prompt injection seams remain.
- Add `mambaTerminalTheme()`: native Trelis I/O for terminal stdin, or scripted
  linear I/O bound to piped/redirected stdin so piped answers can supply
  sequential prompts. A direct default Trelis theme does not provide that
  adaptation and reports `Unavailable` for noninteractive console input.
- Remove the `analyzer` and `dart_style` dependencies. Both existed only for
  the scaffolding tool's parse-aware append intelligence, yet every consumer
  resolved them — including `analyzer`'s tight, conflict-prone version
  constraints. The scaffolder now writes its templates as-is and leaves
  parsing and formatting to the user's own tools. Consequences:
  - `--append` on `mamba command`, `class`, and `service` is plain text
    concatenation: no duplicate-name detection, no `part`-layout rejection, no
    syntax validation of the combined output.
  - `mamba test` loses its file argument and `--append` flag. It always
    creates a fresh suite file and refuses one that already exists; extend
    existing suites by hand.
  - `mamba command <name> <file> --append --test` no longer merges a group
    into an existing suite. An existing suite file skips test creation with a
    notice instead of failing the scaffold.
  - Generated files are no longer formatted; the `SourceFormatter` injection
    seam and `SystemSourceFormatter` are removed from the public API.

See the Mamba 2 upgrade guide for migration steps.

## 1.0.1

- Reject positional argument tokens written before or between explicit command
  tokens. Positionals are command-local inputs and now follow the same
  command-first placement rule as named local inputs; previously such tokens
  silently bound to the selected command's positional declarations. Write
  positionals after the full command path.

## 1.0.0

First stable release. The package and scaffolding executable are versioned 1.0.0.

Changes since 0.18.0 are listed below.

### Breaking

- Generated action commands now require a `value` positional and demonstrate
  command-level validation: blank input throws `MambaException` instead of
  returning a successful message. `mamba command --test` generates runnable
  success and run-phase failure tests for that starter contract. Standalone
  `mamba test` and empty group scaffolds keep generic smoke tests because their
  application behavior is not known to the generator.
- Remove the optional `mamba-cli-maker` skill and its `mamba create --cli-maker`
  setup flag/prompt. Remove `CliMakerPrompt`, `ClixCliMakerPrompt`,
  `CreateProjectCommand.cliMaker` and `cliMakerPrompt`, and the
  `ProjectScaffolder.scaffold` / `DirectoryProjectScaffolder.scaffold`
  `installCliMaker` parameter. Project creation still installs the Mamba
  framework skill for generic agents and Claude Code; all CLI generators remain.
- Retain supplied declaration/application configuration lists instead of copying
  them. Validate at registration; callers must not mutate them afterwards.
  Parsed results and generated snapshots remain immutable. Repeated positional
  cardinality validation moves from constructors to registration, enabling const
  declarations. Manual `RegistryOption` records gain `suffixes`, and
  `RegistryPositional` records gain `valueType`, `suffixes`, and `unique`.
- Make help (`--help` / `-h`) and version (`--version` / `-v`) intrinsic parser
  controls. Remove `MambaBuiltInFlags.help` and `.version`; low-level consumers
  read `ParsedArguments.help` and `.version` instead. Their spellings are
  reserved, and help/completion consumers advertise `Parser.controlFlags`
  separately from the declared inputs in registry records.
- Register no ordinary flags by default. Explicitly register
  `MambaBuiltInFlags.verbose` to retain verbosity, now spelled `--verbose` / `-V`,
  and use `-VV` instead of `-vv`. Dry-run remains opt-in.
- Move argument-aware registry helpers to `Parser`: `resolveCommandPath`,
  `registryForArguments`, and `registeredInputTokenLength`. Structural lookup
  and declaration validation remain registry responsibilities.
- Restrict `package:mamba/mamba.dart` to application authoring, `ValueOf`,
  hooks and their context/stdin types, `MambaException`, production execution,
  built-in declarations/commands, help customization, and intentional Clix,
  Chalk, and YAML convenience exports. Fake-execution results, specialized
  exceptions, parser/registry APIs, and direct completion converters require
  dedicated imports. Implementation validation
  and accumulation helpers are no longer exported from the main barrel.
- Make post-hooks success-only: a pre-hook or `run` failure skips every
  post-hook; an ordinary `postRun` failure skips persistent post-hooks. Handle
  mandatory resource cleanup in application-owned `try`/`finally` blocks.
- Run persistent post-hooks concurrently with `Future.wait(eagerError: true)`
  instead of reverse tree order. Success awaits every hook; the first observed
  failure completes the invocation without cancelling siblings. A first
  observed `Exception` becomes a failure result; a Dart `Error` escapes.
  Later batch failures are consumed and do not replace that outcome.
- Change `postPersistentRun`'s context parameter to read-only `MambaReadContext`.
  Persistent pre-hooks retain mutable `MambaContext`; move context writes there.
- Replace `MambaExecutionError` with `MambaExecutionException` and
  `MambaFailureResult.errors` with one required `error`. Metadata preserves the
  phase, canonical path, and original stack trace. Non-Mamba exceptions are
  normalized to `MambaException` with status 1; successful command output is
  retained when a post-hook fails.
- Allow overlapping and reentrant invocations, and command-instance reuse
  across configured executors and tree placements. Remove the previous
  invocation guard and ownership restrictions. Command state and injected
  metadata remain shared; adapters from one configuration share retained
  context. Use fresh commands and contexts when isolation is needed.

### Added

- Render production failure diagnostics to stderr in Chalk red, respecting
  Chalk's color level. Keep exception messages and fake results plain text.
- Add required, optional, defaulted, and bounded repeated file, folder, and URL
  positionals with the same validation and outputs as their named options.
  Repeated values are immutable and support exact-text uniqueness.
- Add `MambaPreparedOptions.file()`, `.folder()`, and `.url()` alongside prepared
  flags, using short aliases `-f`, `-F`, and `-u`.
- Add literal, case-sensitive `suffixes` arrays to every file option/positional
  form; require a leading dot and a nonempty suffix, such as `.txt` or
  `.tar.gz`, restrict accepted filenames and defaults when nonempty, allow
  extensionless filenames when empty, and emit the upstream
  `$files([.txt, .md])` syntax. File/folder/URL actions also
  apply to manually persistent options, with local overrides taking precedence.
- Correct Carapace required-argument markers and boolean default string types;
  omit URL defaults from native flag state and regenerate the YAML fixture.

### Changed

- Make path validation mixins regex-only metadata. Apply regex constraints
  generically in Parser for named inputs, positionals, and trailing arguments,
  preserving path spelling rules and registration-time default checks. Registry
  snapshots now include path regex patterns instead of omitting them.

### Fixed

- Attribute persistent hook failures to their owning group's canonical path,
  including the application name, rather than to the selected leaf command.

### Documentation

- Add practical executable API examples for commands, executor configuration,
  and every concrete input registration class.
- Correct help customization guidance: extend `HelpFormatter`, or delegate to
  the final `MambaHelpFormatter`; include intrinsic controls in custom output.
- Document Clix as the official prompting toolkit, available directly from
  `package:mamba/mamba.dart`. `ClixInput` avoids the declaration-name collision;
  `Confirm` and native Clix widgets retain their names. Mamba's line-based
  `ClixSelector`/`ClixDirectoryPicker` and cleanup-safe `Spinner.whileRunning`
  were introduced in 0.17.0, not newly added in 1.0.0.
- Add a prompts/components guide with checked examples, explicit I/O injection,
  cancellation/default behavior, and fake-execution boundaries.
- Synchronize setup prompts, skill installation, registration timing, advanced
  imports, opt-in flags, and application-owned configuration guidance with code.

## 0.18.0

### Breaking

- Replace the public `ParsedInputs` object with the generic `ValueOf` function
  passed directly to commands, groups, and hooks. Use `valueOf(handle)` instead
  of `inputs.valueOf(handle)`; remove the public `contains` API without a
  compatibility shim.
- The second field of `ParsedArguments` is now a `ValueOf` function. Readers
  remain bound to one invocation and preserve typed optional/required/defaulted
  reads, declaration identity checks, and immutable parsed collections.

### Added

- Add `PathOption`, `UrlOption`, and their repeatable variants with optional,
  required and defaulted typed handles. Paths preserve text and validate inferred
  Windows/POSIX syntax without filesystem access. `UrlValue` retains original
  text and parsed components for explicit-scheme, host-bearing URLs; automatic
  display and validation errors do not expose URL secrets. Registry records
  distinguish `path` and `url` for future integrations; dedicated Carapace
  producers remain deferred.
- Add the optional `mamba-cli-maker` CLI-design skill. `mamba create` asks
  whether to install it (Enter means no); `--cli-maker` accepts and
  `--no-cli-maker` declines without that prompt. Reject the two flags together.
  Install `mamba-framework` for generic agents and Claude, adding the design
  skill only when selected rather than installing every package skill.

### Updated

- Migrate scaffolding, executable fixtures, examples, user documentation, and
  agent references to direct value readers.

## 0.17.0

Clix-backed scaffolding components and optional project descriptions. This
release changes the public terminal toolkit API and component interactions.

### Breaking

- Replace Terminice with Clix for CLI prompts and generated components, removing
  Terminice's `intl` dependency from Mamba's dependency graph.
- Replace `mamba create`'s positional description and description prompt with
  an optional `--description` option, defaulting to `This is a CLI app`.
- Built-in install/Git prompt adapters now return Futures; await direct calls.
  Their `FutureOr` interfaces still accept synchronous injected implementations.

### Added and fixed

- Use Clix line input for confirmation prompts and numbered, filterable
  selectors and directory browsing. Blank component answers cancel;
  native Clix raw-key menus are not used by these components.
- Re-export Clix with its text prompt named `ClixInput`, preserving Mamba's
  typed declaration `Input`. Add `ClixSelector`, `ClixDirectoryPicker`, and a
  cleanup-safe `Spinner.whileRunning` extension.
- Preserve Enter defaults of install yes / Git no. Closed setup input fails
  instead of retrying indefinitely or accepting defaults.
- Add generated-component execution tests and real Windows console regressions
  for Backspace, cursor movement, Delete, setup choices, and directory browsing.

## 0.16.0

Framework correctness and expressiveness milestone.

### Breaking contracts

- Unconstrained strings accept supplied empty/whitespace content; syntactic
  ownership, not regex validation, decides separate-form option supply.
- Finite repeated positionals reserve mandatory suffixes, without validation
  backtracking. Propagated inputs also apply to their declaring group.
- Effective/generated spelling collisions and incompatible overrides fail early;
  structurally compatible overrides preserve ancestor retained reads.
- Syntax conflicts use explicit occurrences and inherit applicable identities.
- Configured Executors eagerly validate and atomically own command instances;
  adapters share retained scalar context and reject overlap/reentrancy.
- Numeric bounds/defaults/steps are finite and meaningful; stepped doubles require
  both ordered bounds. Duplicate offered choice spellings/entries are invalid.
- Manual RegistryRecord literals add conflicts and defaultCommandPath fields;
  accessor metadata preserves independent requiredness and inherited visibility.

### Added and fixed

- Equals-attached short values (`-o=file`, `-vo=file`) and opt-in MambaEnumValue
  spellings retain exact strings and typed enum outputs.
- Empty default lists and nested accessor containers retain immutable values.
- Child help advertises controls; records preserve conflicts and default paths.
- Static stepped decimals no longer collapse tiny exponent-form representations;
  shell quoting preserves literal choices. PowerShell artifact namespaces are
  injective, with real load-order/re-sourcing/path isolation regressions.
- Windows CI requires PowerShell 5.1 and pwsh runtime tests alongside existing
  Bash runtime, shell syntax, fixtures, examples, and coverage gates.
- Malformed equals attachments with no short option name (`-=`, `-=text`) are
  rejected before command execution; valid empty values such as `-o=` remain
  supported.
- Inherited conflicts are revalidated against effective override requiredness,
  including nested accessor leaves, before command ownership is claimed.
- Fish preserves newline-containing choices through static quoted rules and
  omits tab-containing candidates due to its native description protocol;
  parsing and registry metadata still preserve both exactly.

### Earlier review fixes

The release also includes these fixes from a review of the 0.15.0 surface.
The entries under Breaking change public contracts.

### Breaking

- `CompletionCommand`'s `createFile` callback now receives the generated
  script: `void Function(String path, String contents)` instead of
  `void Function(String path)`. A caller-supplied callback used to be handed
  the path and nothing else, so the command reported success while writing a
  zero-byte file. The generated document is now also built before the
  destination is touched, and the default writer rejects an omitted path
  instead of failing on an empty filename.
- Names may now carry digits inside a word. `max-workers2` and a command named
  `rig2` are legal; `dry__run`, `2fast`, and `verbose!` still are not. Short
  aliases already allowed digits.
- `ChoiceVariadic.defaultValue` is gone. Nothing read it — trailing values reach
  a command through the untyped argument list — so `RegistryVariadic` no longer
  carries a `defaultValue` either.
- Every `RegExp` parameter is spelled `regex`. `NormalPositional`,
  `RepeatedStringPositional`, and `NormalVariadic` took `regExp` while options,
  accessors, and pair options took `regex`; one spelling now covers all of them.

### Fixed

- `CompletionCommand()` declares the shell and path inputs its `run` reads. The
  bare constructor registered neither, so it failed at run time with
  `"bash" isn't a registered subcommand`.
- A nested accessor leaf answers `ParsedInputs.valueOf` through its own
  declaration as well as through the map its root builds. The parser removed
  the leaf from the value set and only registered the root, so a legal
  declaration threw `StateError`.
- A clustered short flag containing `h` records the built-in help handle. `-h`
  and `-xh` now behave the same instead of the latter throwing `StateError`.
- A repeated positional decides whether a word is one of its values before
  reading it, so a malformed value names the declaration that rejected it
  (`'oops' is not an accepted value for files.`) instead of being reported as
  an unregistered command.
- `GroupCommand.runChildCommand` rejects an empty path with a `MambaException`
  and an unknown child with `MambaCommandNotFoundException`, which previously
  nothing threw. It no longer refuses a legal child that shares its group's
  name, and it never returns an `ArgumentError` — an `Error`, which the
  executor's `on Exception` would not have caught.
- The help formatter separates the `Options` and `Commands` sections like every
  other pair.
- `ProcessedStandardInput.text` decodes UTF-8 like `utf8Text`. It applied
  Latin-1 decoding, so a byte above 127 came out wrong.

### Changed

- `SelectedOptions` implements `PairedOptionsDefinition`, so one resolver builds
  the supplied-member map for both group kinds.
- Registry errors name what was wrong: an invalid command name, an empty
  description, a duplicated input, and a duplicated alias each report
  themselves instead of sharing one message that named neither.
- `Parser.parse` documents that `--help` and `--version` end validation for the
  tokens after them.
- `AccessorIntOption.syntax` and `AccessorDoubleOption.syntax` hold the numeric
  patterns the parser matches, so reading an accessor no longer allocates a
  `RegExp` per access.

### Removed

- `CommandRegistry.withInheritedInputs`, which returned `this`.
- `CommandRegistry.helpFlag`, an instance getter that ignored its instance.

### Tests

- `test/fixtures.dart` grew the helpers that had been copied per file: ANSI
  stripping, a temporary project root, one `dart analyze` harness, the
  scaffolding fakes, and the standard-input command.
- The `rig` fixture is now a real command tree — group, children, positionals,
  variadic, flags, option groups, and a nested accessor — so the five
  checked-in completion artifacts pin the converters rather than a root with
  one option. Regenerate with `dart run tool/regenerate_fixtures.dart`.
- Deleted the orphaned `test/fixtures/input_types.dart` and two unused enums.

## 0.15.0

- Rewrote the unregistered term message to name the rejected word and the
  categories that could have matched it. A word typed at the root is reported
  against commands and aliases; once a group owns the registry the message
  says `subcommand` in place of `command`. Positionals are never offered,
  because their names are known only to the parser.
- Added suggestions for an unknown input, naming the closest command or alias
  and which of the two it was. Suggestions match on the prefix that was typed,
  so `--verb` resolves to `--verbose` and the same input always means the same
  completion.
- Named the rejected input in the unknown flag or option message and offered
  the registered flag, option, accessor, or paired or selected group member
  whose name begins with it, which includes a repeatable option.
- Named the rejected letter for an unknown short flag and listed the shorts it
  could have used, because the clustered short parser splits its input into
  single letters and a suggestion would be noise.
- Added `mamba component <prompt|selector|picker|indicator> <name>`, which
  writes `lib/components/<name>.dart`: a plain class that encapsulates one
  terminice call behind one async `render` method, so every component is used
  the same way and a command awaits it rather than blocking on a synchronous
  prompt. The indicator reports through terminice's loading spinner directly
  rather than through the task helper.

## 0.14.0

- Let a group command render its own help. The executor hands a selected
  `GroupCommand` the application `HelpFormatter` and the registry the command
  line resolved to, and `GroupCommand.run` formats that registry when it has no
  `defaultSubCommandPath` to run, so `my-tool remote` lists `remote add` and
  `remote remove`. A group that names a `defaultSubCommandPath` keeps invoking
  that path instead. An ordinary `Command` is never handed the formatter.
- Replaced `interact` with `terminice` for the `mamba create` prompts, and
  re-exported it from `package:mamba/mamba.dart` beside `chalkdart` and
  `yaml_writer`, so an application imports one package and still reaches the
  toolkit Mamba itself prompts with.
- Made the `mamba create` short description an optional second positional, and
  asked for it when it is left off.
- Removed the `.` `mamba create` package name. `mamba create .` is now
  rejected as an invalid package name; `mamba create my_app` still creates
  `my_app` in the current directory.

## 0.13.1

- Wrote a Dart `.gitignore` into every scaffolded project, taken from the
  Toptal gitignore template for Dart, except for its `pubspec.lock` entry so
  a scaffolded application commits its resolved dependency versions.

## 0.13.0

- Started scaffolded application executables at version `0.0.0`.
- Wrote the `mamba create` short description into the generated
  `pubspec.yaml` `description` field.
- Wrote an `AGENTS.md` of Mamba CLI usage and a `CLAUDE.md` pointer to it into
  every scaffolded project.
- Added a `--install` and a `--git` flag to `mamba create` so either setup step
  can be answered without prompting.
- Asked whether to install dependencies during `mamba create`, and reported the
  command that finishes the install when the answer is no.
- Kept installing Mamba skills for scaffolded projects when their dependencies
  are not installed.
- Accepted `.` as a `mamba create` package name to scaffold the current
  directory, which must hold nothing and be named like a Dart package.
- Replaced the implicit `dynamic` behind the bare `List<Flag>`, `List<Option>`,
  `List<Positional>`, and `List<PairOption>` shapes with `List<...<Object?>>`, so
  an input declaration read through a collection keeps a real type.
- Formatted every generated Dart source, so a scaffolded project is
  `dart format` clean before anyone edits it.
- Wrote an `analysis_options.yaml` and an `lints` development dependency into
  scaffolded projects, so `dart analyze` applies lints instead of passing
  vacuously. The generated configuration turns on strict inference and forbids
  bare generics and implicit `dynamic` casts.

## 0.12.0

- Made the project short description a required second argument to
  `mamba create` and used it in the generated executor.
- Made `MambaBuiltInFlags.dryRun` opt-in instead of registering it on every
  executor.
- Moved reusable framework flag declarations into `built_in_flags.dart`.

## 0.11.0

- Added `mamba binary` for scaffolding process-facing executors.
- Added `mamba test` for creating and appending grouped command test suites.
- Added `mamba command --test` support for commands, groups, and appended
  commands.
- Added the `test` development dependency to newly scaffolded projects.

## 0.10.1

- Made `mamba create` install dependencies, Mamba skills for generic agents and
  Claude, and offer Git repository initialization.
- Added the `mamba-framework` package skill.

## 0.10.0

- Added `Executor.fake(standardInput: ...)` for testing piped command input.
- Made `Executor.create()` always use the current process and removed the
  public `MambaProcess` adapter interface.
- Made `CompletionCommand.preset` accept its required nullable `createFile`
  callback as a named parameter.
- Replaced the `SelectedOptions.single` constructor with the `single` named
  option on both the normal and required constructors.
- Renamed command-level `selectedOptionses` to `selectedOptions`.
- Restored nullable command output without automatic success text or coloring,
  and limited process exit-code assignment to failures.
- Added `mamba command --append` for appending generated commands to an
  existing Dart file.

## 0.9.0

- Restored styled help output with richer command, positional, flag, option,
  and option-group formatting.
- Added `--group` support to `mamba command` for scaffolding group commands.
- Added generated completion presets and capped repeated positional values at
  their declared limits.

## 0.8.2

- Adopted Dart 3.13 concise constructor declarations throughout the package,
  tests, examples, generated projects, and documentation.
- Enabled analyzer enforcement for concise constructor declarations.
- Updated public guides and examples to use `ParsedInputs`, typed registry
  records, current executor arguments, and the supported completion APIs.
- Removed root `selectedOptionses` from `Executor`; selected-option groups now
  belong exclusively to commands.
- Made executor-level accessor trees available to every selected command.

## 0.8.1

- Rejected conflicts involving required inputs during registry creation,
  including required paired members and nested accessor leaves.

## 0.8.0

- Added command-level `conflicts` maps for rejecting incompatible flags,
  options, paired or selected members, and dotted accessor leaves.
- Exposed `MambaBuiltInFlags` so built-in declarations can be read through
  `ParsedInputs.valueOf`.

## 0.7.0

### Breaking migration

- Commands and hooks now receive `ParsedInputs` directly; `CommandInvocation`
  has been removed.
- Accessor options resolve through their top-level declaration as immutable
  maps, rather than through nested declaration keys.
- `PairedOptions<T>` and `SelectedOptions<T>` resolve to immutable
  `Map<String, T>` values. Paired groups require all supplied members together;
  their ordinary form returns an empty map when omitted.
- Removed selectable option groups in favor of map-based `SelectedOptions<T>`.

## 0.6.0

- Command resolution now skips option values, including inherited, paired,
  selected, and accessor inputs; aliases resolve to canonical command paths.
- Added scalar and repeatable built-in option defaults, plus required/defaulted
  accessor leaves. Explicit repeatable values replace a configured default.
- Context writes use sealed scalar wrappers (`MambaContextString`,
  `MambaContextBool`, `MambaContextInt`, and `MambaContextDouble`); reads now
  return the primitive directly. Migrate `context.set(key, value)` to
  `context.set(key, MambaContextString(value))` (or the matching wrapper).

## 0.5.0

### Breaking migration

- Input handles now encode required, optional, and defaulted output
  availability. `valueOf` returns the declared type directly; runtime
  `required` modes, `ParsedInputs.require`, and `CommandInvocation.inputs` were
  removed. Mandatory and discretionary positional lists accept only matching
  declaration categories.
- Paired option groups now map their members into one typed aggregate output.
- Commands, hooks, and groups now consume `CommandInvocation` and typed input
  handles instead of string-keyed parsed records. Values after `--` are passed
  as the separate validated `args` list.
- Choice declarations return their registered enum members. Repeatable choices
  support `unique: true`, which rejects duplicate selections.
- Replaced `PairedOptions(variant: true)` with `SelectedOptions<R>` and
  `SelectableOption`; paired groups remain all-or-nothing.
- Execution results now provide exit codes and phase-tagged errors, including
  cleanup failures that retain command output.

## 0.4.0

- Removed defaults from `PairChoiceOption`; paired groups are completed only by
  explicit member input.
- Made inherited option overrides resolve cardinality before typed map
  construction, preventing shadowed options from being resurrected.
- Made built-in help a defaulted global boolean parsed like other flags; the
  executor skips command execution when it is enabled.
- Validated synthesized negated flag spellings, reserved help aliases, and
  serialized positional/name namespaces consistently.
- Preserved every cleanup failure in callback order and broadened closed-pipe
  stdin detection.
- Replaced guessed numeric completion ranges with explicit completion metadata.

## 0.3.0

- Made `Parser.parse` return a sealed `ParseOutcome`: `ParsedInvocation` or
  parser-owned `ParsedHelp`.
- Made `-h` and `--help` exact parser tokens; help is not valid inside bundles.
- Rejected required choice inputs that declare defaults and empty choice sets.
- Enforced documented long/short option dash forms.
- Added paired default handling (superseded in 0.4.0, where pair members no
  longer accept defaults).
- Made `ChoiceVariadic` single-valued; use `RepeatedChoiceVariadic` for many
  trailing choices.
- Deep-froze and semantically strengthened `RegistryMap`; removed legacy
  description-only accessor maps.
- Added negated boolean flags to Carapace specs.
- Added `MambaExecutionError` to preserve non-recoverable primary and cleanup
  failures together.

## 0.2.0

- Added standalone `PairedOptions` groups with group-level `description`,
  `required`, and `variant` registered in their own list.
- Removed the legacy primary `PairedOption` types; pair members now resolve
  directly from their group.
- Missing required pair members are now reported by name.

## 0.1.0

- Added Carapace completion-spec conversion and platform-aware spec writing.
- Added validated, self-describing `RegistryMap` inputs for integrations.
- Added variadics, repeated positionals, persistent inputs, and nested command
  support across command registration, parsing, help, and integrations.
- Updated parser and command APIs to use list-defined input schemas.

## 0.0.1

- Restored the README from the pre-release revision.
- Repeated choice positionals now render one bounded Carapace `positional` slot
  per accepted value (`times` repetitions plus the original) instead of the
  unbounded `positionalany` field, which Mamba does not support.
- Variadics now validate only values after `--` and no longer absorb extra
  ordinary positionals.
- Numeric options now complete a bounded default range of 0 to 1000 through
  `$carapace.number.Range`; doubles format money-style with at most two
  decimal places. String options and non-choice positionals and variadics
  complete `$files` by default.



## 0.0.0

- Added immutable, list-defined command and option schemas.
- Added typed flags, options, accessors, command groups, hooks, and help output.
- Added parsing and validation for typed, paired, repeatable, and inherited inputs.
- Tokens after `--` are passed through as trailing arguments.
- Added `PairString` and `OrString` formatter values for paired-option help.
- Added `PairedOption.variant` for exactly-one `|` alternative groups.


- Added immutable, Yargs-inspired option and command schemas.
- Added Boolean and string options with aliases, defaults, choices, and validation.
- Added strict root command selection, command aliases, and nested command branches.
- Added dotted accessor options represented as immutable nested maps.
- Added required, optional, and discretionary named positional schemas.
- Added merged argument results and structured, non-throwing input errors.
- Added a JSON-backed `task_list` executable with add, delete, update, and list commands.
- Added Acanthis-backed validation for task titles and descriptions.
