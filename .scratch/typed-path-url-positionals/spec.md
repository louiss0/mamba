# Typed file, folder, and URL positionals

Status: ready-for-human

## Goal

Give positional declarations the same path/URL families, validation, and typed
outputs as named options. Add prepared options and file suffix completion without
changing parser acceptance based on completion filters.

## Contract

- Provide `FilePathPositional`, `FolderPathPositional`, and `UrlPositional`, with
  required, optional, and defaulted forms.
- Provide `RepeatedFilePathPositional`, `RepeatedFolderPathPositional`, and
  `RepeatedUrlPositional`, with required, optional, and defaulted forms. Their
  positive finite `times` maximum determines allocation, not suffix or validator
  matching. Explicit tokens replace defaults rather than extending them.
- Reuse named-option validation. Files and folders retain exact strings; URLs
  produce `UrlValue`. Do not access the filesystem or normalize supplied paths.
- Parsed lists are immutable. Optional omission is null, and repeated `unique`
  checks reject exact-value duplicates. Registry validation checks defaults,
  cardinality, and uniqueness before execution.
- Keep URL validation errors and displayed defaults secret-safe.

## Suffix configuration

Every file option and positional form accepts `suffixes`, including required,
optional, defaulted, and repeated declarations. Suffixes filter completion only;
they do not restrict manually supplied values, defaults, or positional ownership.

An empty list means unfiltered file completion. Per the user's final decision,
every suffix must have a leading dot followed by at least one character, using
ASCII letters, digits, dots, underscores, plus or minus. Examples: `.txt`, `.mod`,
and `.tar.gz`. Reject `txt`, `go.mod`, a lone `.`, whitespace, and macro syntax.
Validate both registered declarations and manually constructed Carapace records.
Do not silently add or strip dots.

Suffix lists are retained directly, not defensively copied. Constructors are
const-capable; prefer const lists and do not mutate configuration after
registration. Generated registry snapshots still copy suffixes into immutable
lists. See [retained configuration](../retained-configuration/spec.md).

## Prepared options and exports

Add `MambaPreparedOptions` alongside `MambaPreparedFlags` in
`lib/prepared_flags.dart`:

- `.file(suffixes: ...)`: `--file` / lowercase `-f`.
- `.folder()`: `--folder` / uppercase `-F`.
- `.url()`: `--url` / `-u`.

Factories return fresh declarations for callers to retain, register, and read.
Keep prepared flags available. Export the positional families, prepared options,
and the previously missing `FolderPathOption` from the application barrel.

## Registry and Carapace

- `RegistryOption` gains nullable `suffixes`.
- `RegistryPositional` gains `valueType`, nullable `suffixes`, and nullable
  `unique`. Manual record construction must include these fields.
- Preserve URL redaction in scalar and repeated positional default metadata.
- Emit registered suffixes unchanged: `['.txt', '.tar.gz']` becomes
  `$files([.txt, .tar.gz])`; an empty list becomes `$files`.
- Use `$directories` for folders and `$carapace.net.http.Urls` for URLs.
- Apply producers to each finite positional slot and to named/manual persistent
  options. Compatible local overrides must not inherit stale parent producers.
- Correct required-value markers and boolean default string types, omit native
  URL defaults, and regenerate the rig YAML fixture.
- Completion actions are editing/navigation aids, not parser validation or a
  promise of complete URL discovery or cross-platform shell insertion behavior.

### Upstream references

- [Carapace core macro syntax](https://carapace-sh.github.io/carapace-spec/carapace-spec/macros/core.html)
  documents `$files([<suffixes>])`. Upstream also permits literal suffixes without
  leading dots; Mamba intentionally requires dots.
- [Tagged macro registration](https://github.com/carapace-sh/carapace-spec/blob/v1.9.0/core.go)
  registers `files` as a variadic action.
- Earlier repository context is in
  [Carapace integration](../carapace-integration/spec.md) and
  [path/URL options](../path-url-options/spec.md).

## Verification

- `dart analyze --fatal-infos`: no issues.
- Full suite after mandatory-dot validation: **837 passed, 6 existing shell
  checks skipped**; `.dart_tool/dotted-suffix-full-tests.log`.
- Final focused verification before the feature commit: **540 passed**;
  `.dart_tool/commit-feature-tests.log`.
- Native Carapace **1.8.0** export test passed using the pinned local runtime.
  It verifies dotted suffix filters, aliases, equals supply, compound suffixes,
  directory navigation, and exclusion of dotless filename endings. No URL host
  discovery is exercised.
- **115 Dart examples compile, 54 example tests pass**;
  `.dart_tool/dotted-suffix-examples.log`.
- Global format and `git diff --check` passed.
- API documentation checks and the documentation-site tests/build passed during
  the implementation: no API warnings, 20 site tests, 15 built pages.

## Delivery

The implementation is committed in `9f093b2`, following the retained
configuration refactor in `0448198`. No publication or push was requested.
This spec was reconstructed from the recorded decisions after `.scratch/`
was deleted, then the tracked scratch documents were restored.
