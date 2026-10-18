# Framework review 1.0 — integration checkpoint

## Current repository state

The review baseline was `776efc89dce9860e14eea7e80c64a6787caa00b3`. Integration
has advanced beyond the recovery snapshot below. The current committed point when
this map was updated is `ad3aa9e` on `main`; the working tree also contains
uncommitted parser, help-formatter, and test changes. Do not describe those
uncommitted changes as shipped.

Numeric positional families (12), deprecated-alias warning behavior (16), and
bounded buffered stdin configuration (19) are present in committed code and
history. Their previous “not found”/pending statements below are historical
observations from the earlier review checkpoint, not current findings. Relevant
integration commits are `2ba22c5` (12), `0f576b2` (16), and `3a8ef5d` (19).
The terminal documentation (26) was integrated in `68546b8`. The older
`5fb137b` status is superseded.

A later full `dart test --reporter expanded` run finished with exit code 0:
**1,074 passed, 9 skipped** (`All tests passed!`). The recorded log is
`%TEMP%/mamba-fix-tests.log` (`$env:TEMP\mamba-fix-tests.log` in PowerShell).
That run included uncommitted changes to `lib/help_formatter.dart`,
`lib/parser.dart`, `test/help_formatter_test.dart`, `test/parser_test.dart`, and
`test/registry_test.dart`. It verifies the working tree at test time; it does not
make those edits part of committed `main`.

The terminal-specific audit outcomes have not been rewritten: see
[`docs/migration/26-terminal-verification.md`](../../docs/migration/26-terminal-verification.md)
for its focused-test pass, incomplete process/docs checks, and source-audit
limits. A later full-suite pass is additional evidence, not a retroactive change
to that audit record or a claim of terminal/accessibility certification.

Ticket 27's recorded acceptance correction below remains valuable history, but
its statement that tickets 12, 16, and 19 are absent is obsolete. Do not infer
that every acceptance criterion is met merely from merged code or a green suite;
assess current criteria against current code and recorded checks.

## Historical recovery snapshot

The following notes describe the state at the time of the recovery review; they
are retained to preserve the audit trail, not to describe current `main`.

### Review baseline

`776efc89dce9860e14eea7e80c64a6787caa00b3` on `main`.

### Correction to earlier completion reports

The earlier claim that all 27 tickets were implemented and verified was
incorrect. Merged branches and clean analysis of `lib/` did not establish
acceptance. A prior Spec review returned no usable report; it must not be treated
as a clean review.

At that recovery point, full-project analysis found six removed numeric
authoring parameters in `test/parser_test.dart`. The full test run reported 837
passed, 7 skipped, and 11 failures: nine Clix subprocess timeouts, an executor
assertion inconsistent with ticket 07, and the parser suite failing to compile.
Thus not all failures were baseline-only.

Blind merge conflict resolution had also discarded parser regression groups.
Recovery was in progress; no issue was newly certified complete by that map
snapshot.

### Recovery evidence at that time

- Executor and registry suites: 225 tests passed after correcting the final-
  bundled-option assertion; an additional registry collision regression was
  subsequently added.
- Parser numeric authoring parameters had been migrated to range records; lost
  parser coverage was restored without dropping the newer negatable-flag tests.
  Parser suite: 155 tests passed.
- Final full-project `dart analyze`: no issues found.
- Final full `dart test --reporter expanded`: 994 passed, 7 skipped, 9 failed.
  All nine remaining failures were in `test/clix_process_test.dart`, each
  reporting `Bad state: Clix fixture did not exit.` These matched the baseline
  failure category, but the full suite was NOT green and the underlying cause
  was not diagnosed.
- Recovery review: no concrete correctness findings; the owning registry-suite
  coverage gap was addressed with cross-family short-alias collision tests.
- The proposed `const class Alias` review fix was rejected by the analyzer and
  reverted. The original `final class const Alias` declaration is valid.
- Registry short-alias lookup delegated to the shared syntax helper.
- At that point, numeric positionals (12), deprecated alias warning delivery
  (16), and bounded stdin configuration (19) were not found in current code
  inspection; acceptance was then pending.
- Tickets 09, 17, 25, 26, and composed verification 27 still required
  substantive acceptance checks. No claims were made about unavailable checks.

### Session cleanup

Confirmed-finished review2 flags/scaffold and validation sessions were released
through Orca, including output archival. Confirmed-finished syntax and ranges
sessions were initially retained by Orca for user takeover, then explicitly
closed after user authorization. Their worktrees, commits, and edits remain
intact. Unfinished/unverified sessions remained open per the user's explicit
choice.

### Source pointers

- Specs: [issues/](issues/)
- Ledger: [implementation.md](implementation.md)
- A release, version bump, tag, publish, worktree deletion, or branch deletion
  remained outside that effort.
