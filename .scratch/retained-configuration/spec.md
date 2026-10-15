# Validated, retained declaration/configuration lists

Status: ready-for-human

## Approved scope

The user asked to keep suffix-bearing classes const, then requested an audit of
other copied lists. A decision handshake selected **all declaration/configuration
inputs**, while preserving immutable generated snapshots and parsed results.

## Contract

- Retain caller-provided choices, defaults, paired/selected/accessor members,
  aliases, command/input lists, propagated declarations, default command paths,
  executor configuration, selector choices, and conflict-member lists. No
  protective constructor copies.
- Retain suffix lists in the subsequent typed positional/completion feature.
- Registry/executor construction validates declarations. Move repeated positional
  `times` validation to registration, allowing const constructors. Caller changes
  before registration are visible to validation.
- Prefer const collections. Do not mutate declaration/application configuration
  after registration: validation is not automatically rerun on external mutation.
- Generated registry records, resolved conflict metadata, exception/result paths,
  parsed lists, and aggregate maps remain immutable.
- Freeze option fallback lists when producing parsed results, not at declaration
  construction. Positional fallback lists continue through typed `freezeValues`.
- Per the user's final correction, suffixes require a leading dot followed by at
  least one literal suffix character, such as `.txt`, `.mod`, or `.tar.gz`.
  Reject `txt`, `go.mod`, and a lone `.` at registration and when converting manual
  Carapace records. Parser acceptance remains independent of suffix filters.

## Changes and test seams

- `lib/command.dart`: retain declaration/default/member/configuration arrays,
  provide const-capable eligible constructors, and freeze typed parsed defaults.
- `lib/registry.dart`: retain input configuration, validate cardinality at
  registration, and keep generated alias snapshots immutable.
- `lib/executor.dart`: retain caller-owned configuration.
- `lib/parser.dart`: produce immutable typed option defaults at parse time.
- `lib/components.dart`: retain selector choices.
- Matching root-library suites cover identity retention, const compilation,
  validation without copying, and immutable parsed defaults/snapshots.
- README, migration notes, changelog, and option/argument references describe
  ownership and validation timing.
- [Typed positional and suffix completion](../typed-path-url-positionals/spec.md)
  records the subsequent extension of this contract to the new families.

## Verification

- The isolated refactor snapshot was analyzer-clean and format-clean. Its
  behavior tests passed; a documentation-example timeout on the fresh snapshot
  passed on retry. Intermediate cleanup removed pre-existing duplicate exports
  and an unused helper to keep that commit analyzer-clean.
- Final combined `dart analyze --fatal-infos`: no issues.
- Latest full suite after mandatory-leading-dot validation: **837 passed, 6
  existing shell checks skipped**; `.dart_tool/dotted-suffix-full-tests.log`.
- Final focused feature verification: **540 passed**;
  `.dart_tool/commit-feature-tests.log`.
- Global formatting: **61 Dart files, no changes**; `git diff --check` passed.
- Native Carapace **1.8.0** suffix export checks passed in the full suite. No
  cross-platform shell-insertion claim is made.
- Executable documentation: **115 examples compile, 54 example tests passed**;
  `.dart_tool/dotted-suffix-examples.log`.
- API documentation checker passed with no warnings/errors. Documentation-site
  tests passed **20 tests**; the build produced **15 pages**, with existing
  chunk/site-sitemap warnings.

## Delivery

The refactor is committed in `0448198`; the typed positional/completion follow-up
is committed in `9f093b2`. No publication or push was requested.
This spec was reconstructed from the recorded decisions after `.scratch/`
was deleted, then the tracked scratch documents were restored.
