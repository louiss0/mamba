# Migration

The 1.0.0 sections describe unreleased changes since 0.18.0. Older sections
record the behavior introduced in those releases; where superseded, follow the
1.0.0 guidance instead. Package versions and publication are not changed by
this guide.

## 1.0.0: regex metadata and parser-owned validation

Input declarations describe constraints rather than executing value-validation
callbacks. Path/file/folder mixins now expose regex metadata through the same
internal protocol as string constraints. Parser checks complete supplied tokens
against these regexes before typed conversion, including positional inputs.
Existing Windows/POSIX spelling rules, raw-text preservation, const construction,
and secret-safe errors are unchanged.

Invalid configured defaults still fail at registry creation, using the same
regex metadata. Path `pattern` fields in registry records now contain their
regex patterns rather than null or the generic positional pattern. Dedicated
imports do not turn internal validation mixins into supported extension points;
the old `acceptsPath` and static path-validation methods have been removed.

## 1.0.0: typed file/folder/URL positionals and suffix completion

Use `FilePathPositional`, `FolderPathPositional`, or `UrlPositional` for required
positionals, and their `.optional` / `.withDefault` factories for discretionary
positionals. Repeated counterparts are `RepeatedFilePathPositional`,
`RepeatedFolderPathPositional`, and `RepeatedUrlPositional`; they share the option
families' validation, typed outputs, immutable defaults/lists, and exact-text
uniqueness, with a finite positional `times` maximum.

File options and positionals accept `suffixes: ['.txt', '.md']` for Carapace
suggestions, emitted as `$files([.txt, .md])`. An empty array offers all files.
Suffixes do not restrict manually supplied values. File option and positional
constructors retain suffixes directly and can be const. A leading dot is mandatory:
use `.txt`, `.mod`, or `.tar.gz`; `txt`, `go.mod`, and a lone `.` are rejected
at registration. Manual Carapace records follow the same rule at conversion.

Prepared options are factory methods in `MambaPreparedOptions` (in
`prepared_flags.dart`): `.file(suffixes: [...])`, `.folder()`, `.url()`. Retain
each result and register it explicitly. The shorts are `-f`, `-F`, `-u`.
Existing `MambaPreparedFlags.dryRun` and `.verbose` remain unchanged.

Manually constructed `RegistryOption` records now include nullable `suffixes`.
`RegistryPositional` records include `valueType`, nullable `suffixes`, and nullable
`unique`; prefer `CommandRegistry.toRecord()` to constructing records manually.
Carapace value-taking flags now use `=` whether the declaration is optional or
required, with `!` separately marking required presence; regenerate checked-in
specs. URL default display text is no longer sent to native flag state.

## 1.0.0: retained declaration and application configuration

Caller-supplied lists are validated, not defensively copied: choice/default lists,
suffixes, group/accessor members, aliases, command/input lists, propagated inputs,
default command paths, and executor configuration. Conflict configuration is
also retained directly, including its member lists. Prefer const collections;
do not mutate configuration after registration. Validation is not a guarantee
against subsequent external mutation.

Parsed results and generated registry snapshots remain immutable. List defaults
are frozen when producing parsed values instead of at declaration construction.
Repeated positional `times` is now validated by `CommandRegistry.create` or
`Executor` construction, not by the positional constructor. Existing invalid
cardinalities still fail before execution, while constructors can be const.

## 1.0.0: application-only main library exports

`package:mamba/mamba.dart` exports command/input authoring, `ValueOf`,
`Executor`/`MambaExecutor`, built-in declarations and the completion command,
help customization types, plus UI conveniences. `ValueOf` stays because command authors use it in typed
`Command.run` overrides. Clix (except its colliding `Input` name), Chalk, and
YAML remain intentional convenience exports.

Move optional and advanced APIs to dedicated imports:

- Hooks and `GroupHelp`: `package:mamba/command.dart`.
- Context, keys, and scalar wrappers: `package:mamba/context.dart`.
- Buffered stdin: `package:mamba/processed_standard_input.dart`.
- Fake-execution results, phases, and exception metadata:
  `package:mamba/executor.dart`.
- User-facing and integration exceptions: `package:mamba/errors.dart`.
- Parser and parse exceptions: `package:mamba/parser.dart`.
- Registry, record metadata, and path exceptions: `package:mamba/registry.dart`.
- Direct completion converters and Carapace writer:
  `package:mamba/integrations.dart`.

`PairedOptions`, `SelectedOptions`, `HelpFormatter`, `MambaHelpFormatter`, styled
help fragments, and `MambaColors` remain available from the main barrel. Import
`package:mamba/registry.dart` only when naming a custom help callback's registry
parameter explicitly; overridden parameters may also infer that type.

Context and stdin remain optional production features. Only their convenience
exports move; their behavior and direct source imports do not change. Existing
tests need the executor import to name `MambaSuccessResult`/`MambaFailureResult`.
Newly scaffolded tests include that import automatically.

The main entry point also excludes these implementation helpers:

- `RegExpValidated`, `ChoiceValidated`, `NumericRangeValidated`,
  `NumericStepValidated`, and `DefaultValue`;
- `RepeatedPositionalDefinition`, `RepeatableOptionDefinition`, and
  `PairedOptionsDefinition`;
- `RegistryPositionalCardinality`, `valueKindOf`, `CommandHelp`, and
  `isClosedPipeFileSystemException`.

Use concrete declarations and their exported handle types, `ValueOf` for reads,
and `PairedOptions`/`SelectedOptions` for groups. These implementation helpers
are not supported extension points of the main entry point. No parsing or
execution behavior changes with this restriction. See the explicit `show`
lists in `lib/mamba.dart` for the main-entry-point inventory.

## 1.0.0: explicit ordinary flag registration

The executor no longer registers ordinary flags by default. To retain
`--verbose` / `-V`, explicitly register `MambaBuiltInFlags.verbose`, for example
with `flags: [MambaBuiltInFlags.verbose]` on the executor. Register dry-run
explicitly as before. Command-local and propagated group registrations also
remain available.

Register a declaration before reading it through `valueOf`. Without
registration, `--verbose` and `-V` fail parsing, and the verbose declaration
is not a valid reader handle. Verbose-prefixed bundles such as `-Vo=file`
require an explicit `V` flag declaration as well as the `o` option.
Help (`--help`, `-h`) and version (`--version`, `-v`) remain intrinsic parser
controls and need no registration.

## 1.0.0: parser-owned help/version controls

Help (`--help`, `-h`) and version (`--version`, `-v`) are recognized by every
parser without registered declarations. Verbosity now uses `--verbose` / `-V`.
Update verbose bundles from `-vv` to `-VV` and prefixes such as `-vo=file` to
`-Vo=file`. The registry rejects input names `help` and `version` and short
aliases `h` and `v`; `V` is available to ordinary declarations.

Remove `MambaBuiltInFlags.help` and `.version` registrations and handle reads.
Read `ParsedArguments.help` and `.version` instead. Token detection methods
`isHelp`, `isVersion`, and `isControl` now belong to `Parser`.

Argument-aware registry helpers move to the parser: use
`Parser(registry).resolveCommandPath(...)` and `.registryForArguments(...)`,
or `Parser.registeredInputTokenLength(registry, token, next: next)` for token
widths. Structural registry path lookup and declaration validation remain.

Registry records contain only declared inputs. `MambaHelpFormatter` and all
completion converters add `Parser.controlFlags` metadata so help/version
remain visible at every command scope. Custom help renderers can use this
metadata too. Separate-value ownership checks are inlined in the parser;
`lib/src/token_ownership.dart` is removed.

## 1.0.0: command instance reuse

Command instances are no longer claimed by one configured executor or limited
to one placement. Reuse across configured executors and different tree paths
is allowed; normal name, alias, input, and default-path validation remains.
The 0.16.0 ownership restrictions described below no longer apply.

Reused instances share mutable command state and framework-injected metadata.
Constructing an executor with a shared `CompletionCommand` replaces that
command's `registryRecord`; group help is assigned for the selected placement
during execution. Use fresh instances when independent state and metadata are
required. Scalar hook context remains scoped to the configured executor,
unless the same context is explicitly injected into several configurations.

## 1.0.0: overlapping and reentrant execution

The executor no longer rejects overlapping or reentrant calls, including calls
through different adapters of the same configured executor. Command instances
and retained context are still shared. Coordinate application-owned state and
effects, or use separate configured executors when invocations need isolation.
Each invocation waits for its own persistent post-hook batch until success or
the first observed failure.

## 1.0.0: fail-fast hooks and concurrent persistent post-hooks

Post-hooks run only after all pre-hooks and the selected command's `run`
succeed. Any persistent pre-hook, command `preRun`, or `run` exception skips
every post-hook. An ordinary `postRun` exception also skips persistent
post-hooks. Move mandatory failure cleanup into application-owned
`try`/`finally` blocks.

Persistent pre-hooks remain sequential, outermost-first. Persistent post-hooks
run concurrently using `Future.wait` with `eagerError: true`, rather than in
reverse order. They share
a read-only context view and must not depend on another post-hook finishing first.
Change the context parameter of `postPersistentRun` from `MambaContext` to
`MambaReadContext`. Move any context writes to `prePersistentRun`; post-hooks
can use `get`, but not `set`. Success waits for all hooks. On the first observed
failure, execution returns immediately: an `Exception` becomes a failure
result, while a Dart `Error` escapes. Siblings are not cancelled and can produce
effects after execution returns. Later failures, including `Error`s, are
consumed and do not replace the result.

Rename references to `MambaExecutionError` to `MambaExecutionException`. This
metadata type implements `Exception` and retains the phase, canonical command
path, and original stack trace. A thrown `MambaException` is retained; another
caught exception is normalized to a `MambaException` with its string message and
status 1, rather than preserving the original exception object.

Replace `MambaFailureResult.errors` with the single required `error` field.
Change constructor arguments from `errors: [error]` to `error: error`, and
replace `result.errors.single` or `result.errors.first` with `result.error`.
`message` and `exitCode` describe that error. Successful command output is
retained when a post-hook fails. Persistent hook error paths identify the
owning group instead of the selected leaf.

## 0.18.0: optional CLI-design skill

`mamba create` now asks a third setup question, whether to install
`mamba-cli-maker`; Enter declines. Use `--cli-maker` or `--no-cli-maker` to
answer that step without prompting; they cannot be used together. Existing
scripts using `--install --git` must add one of these flags or supply the third
answer. `mamba-framework` remains installed for generic agents and Claude,
using `--skill mamba-framework` rather than `--all`; the design skill is added
only when selected. Declining Dart dependency installation does not skip skill
installation or its external commands.

## 0.18.0: direct value readers

Commands and hooks receive an invocation-bound `ValueOf` function instead of a
`ParsedInputs` object. This is a breaking API change; no compatibility wrapper
or public presence-query method is retained.

| Before | After | Author action |
| --- | --- | --- |
| `run(ParsedInputs inputs, List<String> args)` | `run(ValueOf valueOf, List<String> args)` | Change the first parameter in commands, groups, and every hook to `ValueOf`. |
| `inputs.valueOf(handle)` | `valueOf(handle)` | Call the reader directly. Required/defaulted types, optional nullability, enum values, and immutable collections are unchanged. |
| `inputs.contains(handle)` | No presence-query API | Read optional values and check for null. Defaults and group maps remain readable directly. Use declaration-level conflicts for explicit-occurrence constraints; occurrence tracking stays internal. |
| `Parser(registry).parse(args).$2` returns `ParsedInputs` | The second field is a `ValueOf` function | Call the returned reader with a retained declaration. Tests needing a reader can obtain one from the parser or supply a typed generic function. |

The same reader is passed through an invocation's commands and hooks. A retained
reader stays bound to its original invocation; it does not depend on global
state or change when the executor handles another invocation. Reading an
unregistered declaration still raises `StateError`.

## 0.17.0: Clix components

Terminice is replaced by Clix. Mamba's argument parser is unchanged.

| Before | After | Author action |
| --- | --- | --- |
| `terminice` and Terminice types re-exported from Mamba | Clix re-exported; toolkit text input is `ClixInput`, while `Input` remains Mamba's declaration | Replace Terminice calls/types. Import Clix directly with a prefix if you prefer its original `Input` name. |
| Synchronous built-in setup prompts | Clix install/Git adapters return Futures; prompt interfaces accept `FutureOr` | Await direct adapter calls. Existing synchronous injected install/Git prompt implementations still work. |
| Optional positional description and a description prompt | Optional `--description` option, defaulting to `This is a CLI app` without prompting | Use `mamba create my_app --description "Manage my application."`. Remove `DescriptionPrompt`/`ClixDescriptionPrompt` implementations and the `descriptionPrompt` constructor argument. |
| Arrow-driven generated selectors and directory pickers | `ClixSelector` and `ClixDirectoryPicker` use typed/numbered line input | Regenerate or update existing component files; enter a number, filter with text, or submit a blank line to cancel. |
| Esc cancellation in rich generated input | Blank-line cancellation in generated prompts, selectors, and pickers | Update interaction instructions; a raw-key cancellation contract is not retained. |
| `LoadingSpinner`, `SpinnerStyle`, and a non-started spinner factory | Clix `Spinner` starts on construction; `SpinnerType` chooses frames | Replace spinner types and use `whileRunning` for automatic completion/failure/stop. `SpinnerType.line` uses ASCII frames. |
| Missing setup input could fall through to defaults | Closed input raises a command failure | Supply complete piped answers or run interactively. Bare Enter still means install yes / Git no. |

Clix is the official prompting toolkit and is intentionally exposed through
`package:mamba/mamba.dart`; no separate dependency/import is required for those
exports. See the [prompts guide](https://mamba-docs.onrender.com/guides/prompts/)
for direct usage and I/O injection. Await a generated component's `render()`;
it has no `call()` method. Blank-line cancellation belongs to the generated
text wrapper and Mamba's selector/picker adapters, not every native Clix prompt.

Clix has no native filesystem picker; `ClixDirectoryPicker` is Mamba's
Clix-backed adapter. Native Clix `Select`/`Search` are still re-exported, but are
not used by the generated components. Mamba no longer pulls in `intl` through
Terminice; dependencies declared by an application remain its responsibility.

## Framework correctness and expressiveness migration

These changes were introduced in Mamba 0.16.0. They repair retained-handle
guarantees and make syntax, scope, declaration validity, and generated metadata
agree. This is historical upgrade guidance, not the complete 1.0.0 contract:
command ownership and overlap guards, reverse-order failure cleanup, `contains`,
and the `v` verbosity alias described below have since been superseded by the
1.0.0 and 0.18.0 sections above.

## Individual behavior changes

| Change and rationale | Before | After | Author action |
| --- | --- | --- | --- |
| Syntax owns values; shell tokenization is already complete | Unconstrained strings rejected empty/whitespace values, and validators could swallow options | Every supplied String is accepted by default; a separate option-looking string token reports missing supply | Add an explicit whole-content regex when needed. Replace `--label --help` with `--label=--help` for literal text. Signed numeric handling remains numeric. |
| Equals-attached short syntax is deliberate and bounded | `-o=file` was split into short letters | `-o file`, `-o=file`, `-vo=file`, `-vo=`, and `-o=a=b` work | Use equals when bundling a final value-taking short. `-ofile`, `-vo file`, valued flag-only bundles, and value-taking prefix members remain invalid. |
| Finite positional ownership preserves required suffixes | A repeat could consume a destination or stop at validator rejection | `copy a out/` allocates one source and one destination for sources `times: 3` followed by a required destination | Replace validator-delimited grammars with a declared finite layout. For unbounded lists use repeated named inputs or the separate trailing channel. |
| Propagation includes the declaring group | Propagated settings only applied below the group | The group and all descendants accept/validate the setting | Audit direct group invocations and defaults. Keep local declarations local; placement before a child does not change applicability. |
| Each effective spelling has one owner | Cross-kind/generated collisions could silently win by order | Long, short, generated negative, and accessor collisions fail declaration validity | Rename a competing input or disable negation. `cache` with generated `no-cache` cannot coexist with an explicit `no-cache`. |
| Compatible overrides preserve retained types | Incompatible shapes could shadow; ancestor reads could be unknown | Same kind/output type/cardinality overrides use descendant validation/defaults; both handles read the effective value | Preserve the ancestor type. Accessor overrides explicitly retain every ancestor container and leaf path; added fields are allowed, implicit deep merging is not. |
| Total typed storage honors accepted defaults | An empty default list or empty nested accessor container could be omitted | Accepted empty defaults and all accessor containers are immutable, non-null stored values | Retain and read root, nested, and leaf handles normally. Optional leaves remain nullable; required leaves still fail when missing. |
| Conflicts describe CLI syntax rather than defaults | Defaults activated conflicts; ancestor edges could be lost | Explicit occurrences activate conflicts, including `--no-cache` resolving false; applicable edges inherit by identity | Keep effective-value business rules in application code. Do not use `contains` as an explicit-supply query: it still means stored-value presence. |
| Configured ownership prevents metadata rebinding | Reusing a command could mutate an existing application's completion/help metadata | Construction validates the entire tree/defaults, then claims identities atomically; duplicate placement/cross-owner reuse fails early | Create fresh command instances for different owners or paths. Aliases, same-class fresh instances, and shared immutable declarations remain valid. |
| Context lifetime and overlap match the owner | Different adapters could allocate separate default context | One retained scalar context is shared across adapters; injected context retains identity; overlap/reentrancy raises StateError | Await sequential execute calls. Use separate configurations with fresh commands for parallel work. The guard releases after every exit, including escaping Errors. |
| Numeric constraints cannot silently do nothing | Missing stepped bounds/non-finite values could be accepted as declarations | Bounds/defaults are finite; a step is finite/positive and needs both ordered bounds; defaults obey range/step rules | Add finite bounds and replace malformed defaults. Explicit numeric supply remains signed decimal, not exponent/NaN/infinity syntax. |
| Enum-owned spelling is opt-in, with unambiguous offered sets | All enums used member names; duplicate choices could pick the first match | Implementing MambaEnumValue uses its exact String value without name aliases; ordinary enums retain names | Update CLI callers only when adopting the interface. Remove duplicate offered spellings/entries; collisions among unoffered members do not invalidate narrowed choices. |
| Metadata and artifacts faithfully describe declarations | Accessor requiredness/visibility, conflicts/default paths, or tiny decimals could be lost; PowerShell namespaces could collide | Metadata retains relationships/default paths/requiredness; hidden containers hide descendants; finite decimal candidates use full decimal text; PowerShell names use injective namespaces | Regenerate and reinstall completion scripts. Adapt manual RegistryRecord literals to include `conflicts` (an empty map if none) and nullable `defaultCommandPath`. RegistryCommand adds optional equivalents; RegistryAccessor.value adds `required`, defaulting false. |

## Controls and default dispatch

Default commands apply when no child is explicitly selected at their scope,
including invocations with flags/options. Group defaults apply after the group
is selected. Root help without a root default does not implicitly select a
child group's default. Help describes the explicit scope, not its implicit
default; version and help may be requested together.

Controls retain order-sensitive bypass: errors before a recognized request fail,
later ordinary tokens are ignored, and required/relationship/positional/trailing
checks are bypassed. The entire control-bearing short token is validated, so
`-hx` or a valued flag-only bundle does not hide an error. Option-owned control
text and values matching command names never change controls or dispatch.

## Preserved boundaries and deferred work

- The first delimiter starts separate immutable raw trailing arguments; later
  delimiters remain literal text. ChoiceVariadic still validates at most one
  offered spelling and returns raw strings, not an enum handle.
- Ordinary repetition remains finite. Paired/selected groups remain local and
  produce immutable aggregate maps. No independently readable grouped-member,
  exactly-one flag, directed dependency, or generalized relationship API is added.
- Effects and their mocks remain application-owned. Fake execution only detaches
  process delivery; it does not capture file/network/domain effects.
- Success remains status zero. Nonzero statuses are exception-driven. Cleanup
  catches Exception, not Error; successful pre-hooks earn post-hooks, persistent
  cleanup reverses order, and the first caught failure owns the status. Guard
  release is guaranteed even when remaining Error cleanup is not.
- The declaration value family stays closed. Duration, Uri, path, DateTime,
  application codecs, numeric positionals, environment/config provenance,
  optional/implicit option values, dynamic completion, unbounded ordinary
  positionals, and a new numeric enumeration cap are deferred.
- Shell enforcement is best-effort, not five equivalent parsers. Literal choices
  are shell-escaped, and dash-leading option values use inline supply. Runtime
  tests cover Bash and PowerShell; Zsh/Fish syntax and Carapace artifacts are
  separate evidence. Carapace retains its native macro/modifier/environment
  interpretation of values: application authors own those semantics, and YAML
  quoting does not make them literal. No additional Carapace rejection policy or
  helper/provider is added. Fish uses static quoted rules for newline-containing
  choices and omits tab-containing candidates because its native protocol treats
  tabs as descriptions; those values remain legal input and faithful metadata.
  PowerShell executable registration remains case-insensitive.
- Large stepped-double materialization remains a resource risk. The existing
  PowerShell integer range cap remains; no shared configurable cap is introduced.
- Unrelated prompting/styling/YAML exports and the declaration hierarchy remain.

Historical review/interview notes were local scratch artifacts and are not
shipped in the repository or package. Distinguish executed checks, local skips,
and configured CI gates: adding a gate is not evidence that a hosted CI run
has already passed.
