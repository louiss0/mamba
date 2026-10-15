# Data-only path metadata and generic Parser regex checks

Status: ready-for-human

## Request and approved decision

The user reiterated that registered input declarations must not carry executable
value validators. Replace the path mixins' validation methods with regex data,
and make Parser react to regex metadata generally rather than dispatching to
path-specific methods on declarations.

A decision handshake explicitly retained registration-time default checks:
invalid configured defaults must still fail before an invocation runs. Registry
may check the same regex metadata without calling declaration validators.

## Contract

- `PathValidated`, `FilePathValidated`, and `FolderPathValidated` describe their
  accepted spelling through the `RegExpValidated` protocol. They expose shared
  regex data, not `acceptsPath` or static path-validation methods.
- Preserve existing host-independent POSIX/Windows inference, ordinary and
  extended drive/UNC rules, device-name restrictions, file extensions, folder
  separators, exact input spelling, and const-capable declarations.
- Parser checks regex metadata against the entire supplied token before typed
  conversion. Named, accessor, paired/selected, and positional inputs share the
  same parsing path. Trailing arguments use the same generic regex matcher.
- Preserve regex flags and existing contextual diagnostics. Path errors do not
  echo raw values; URL parsing continues through the validating `UrlValue`
  factory and keeps secret-safe errors.
- Registry validates configured defaults with the same regex metadata, retaining
  early failures, repeated/default uniqueness, and cardinality checks.
- Path snapshot `pattern` fields now contain actual path patterns rather than
  null for named paths or the generic any-token pattern for positionals.
- Keep mandatory leading dots for completion suffixes, direct configuration-list
  retention, immutable generated snapshots/results, and typed output unchanged.

## Implementation

- `lib/command.dart`: replace procedural path validators with composed regex
  metadata. Document dialect selection, ordinary names, and extended paths near
  their constant pattern fragments. File/folder patterns add their shape rules
  to the shared path spelling pattern. Remove the unused suffix-list fallback
  getter body; every concrete file declaration already retains its own field.
- `lib/parser.dart`: check regex constraints before typed conversion for all
  regex-bearing inputs. Remove `_path`, `_regex`, and `_positionalValue`
  acceptance dispatch; route positionals through `_parseValue`. Use generic regex
  metadata for trailing arguments instead of gating on `NormalVariadic`.
- `lib/registry.dart`: remove the declaration-method call for path defaults and
  use the existing whole-value regex check, preserving path-specific errors.
- Matching root-library suites cover shared metadata across all path declaration
  forms, whole-value and flag-sensitive regex checks across input placements,
  dialect/UNC/device edge cases, default failure timing, and snapshot patterns.
- README, migration notes, changelog, and option/argument references document
  validation ownership and the snapshot metadata change.

## Verification

- Compared all three new path regexes with the previous validators on **48,770
  distinct path strings**, including generated dialect/component mutations.
  Replayed the saved expectations against the actual declaration regexes:
  **zero mismatches**. The temporary scripts/corpus live under `.dart_tool/`;
  checked-in tests retain independently specified literal regressions.
- `dart analyze --fatal-infos`: no issues.
- Final full suite: **846 passed, 6 existing shell checks skipped**;
  `.dart_tool/regex-validation-full-tests.log`.
- Coverage gate: **3,385 measured library lines, zero uncovered**, respecting the
  existing coverage-ignore annotations; `.dart_tool/regex-validation-coverage.lcov`.
- `dart format --output=none --set-exit-if-changed .`: 61 files, no changes.
- `git diff --check`: passed.
- Executable documentation: **115 examples compile, 54 example tests passed**;
  `.dart_tool/regex-validation-examples.log`.
- API documentation checker: no warnings/errors;
  `.dart_tool/regex-validation-api-docs.log`.
- Documentation site: **20 tests passed**, **15 pages built**; logs use
  `.dart_tool/regex-validation-docs-*`.

Verification was local on Windows; no additional cross-platform execution claim
is made. The user requested a local commit after verification; publication is
outside this task. The unrelated skill-file changes are excluded.
