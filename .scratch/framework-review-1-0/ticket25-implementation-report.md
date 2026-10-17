# Ticket 25 implementation report

## Scope and base

- Isolated branch: `louiss0/finish25-diagnostics`.
- Started clean at `17a3e414` (`git merge-base --is-ancestor 17a3e414 HEAD` succeeded).
- Read the entire ticket, AGENTS, CONTEXT, domain guidance, and Dart/TDD skills.
- Tested at the preapproved declaration/registry, Parser, and Executor.fake seams.

## Changes

- Choice errors list exact offered enum CLI spellings using the existing shared
  `choiceSpelling` interpretation, including enum-owned custom values. Covered
  ordinary/repeatable options, pair/selected members, accessor leaves,
  positionals, and trailing choices.
- Conversion/regex/range/step attribution uses long named-input identity, full
  dotted accessor path, or positional identity. Numeric and choice conversion
  errors omit the rejected value rather than adding disclosure.
- Input suggestions suppress hidden flags/options and entire hidden accessor
  subtrees, and offer only parseable dotted leaves. Empty containers contribute
  no candidates. Explicit hidden inputs remain accepted.
- Effective override visibility and offered choices remain registry-owned;
  retained compatible ancestor and local handles still read the effective value.
- Added Executor.fake coverage for URL-safe failures and unchanged parse phase,
  command path, and exit-code metadata. Updated the CLI test's exact choice-error
  expectation without weakening its assertions.
- Added diagnostic reference guidance and a ticket-specific migration note.
- No registry/helper API changes were necessary: existing applicable inputs and
  the shared choice-spelling helper already supplied the correct interpretation.
- No command routing, validation order, executor handling, verbosity/dry-run
  policies, general redaction, release/version, or publishing changes.

## Verification

- Red/green: custom choice alternative test failed with the old message, then
  passed after the first production change.
- Red/green: dotted conversion, short/repeated conversion, and positional identity
  regressions failed before attribution changes, then passed.
- Red/green: trailing-choice alternatives, hidden visibility, and parseable-leaf
  regressions failed before their production changes, then passed.
- Focused final run: `dart test test/parser_test.dart test/executor_test.dart
  --reporter expanded`: **241 passed**. Log: `ticket25-focused.log`.
- `dart analyze`: **No issues found**. Log: `ticket25-analyze.log`.
- `git diff --check`: clean.
- Full-suite verification: pending final process completion.

## Full-suite accounting

The first full-suite shell command hit the tool's 240-second execution limit;
its partial log is retained as `ticket25-full-test.log`. It did not produce a
suite verdict and is not counted as a completed run. Verification was restarted
as a process without that shell deadline, saving complete stdout/stderr to
`ticket25-full-test-complete.log` and `ticket25-full-test-stderr.log`; no tests
were disabled, weakened, deleted, or given longer test-level deadlines.

The coordinator supplied a baseline of 994 passed, 7 skipped, and 9 Clix fixture
timeouts. Any additional failure categories in the completed run must be
reported explicitly rather than attributed to that baseline without evidence.
