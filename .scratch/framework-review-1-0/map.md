# Framework review 1.0 — integration checkpoint

## Review baseline

`776efc89dce9860e14eea7e80c64a6787caa00b3` on `main`.

## Correction to earlier completion reports

The earlier claim that all 27 tickets were implemented and verified was incorrect. Merged branches and clean analysis of `lib/` do not establish acceptance. A prior Spec review returned no usable report; it must not be treated as a clean review.

The full-project analysis found six removed numeric authoring parameters in `test/parser_test.dart`. The full test run reported 837 passed, 7 skipped, and 11 failures: nine Clix subprocess timeouts, an executor assertion inconsistent with ticket 07, and the parser suite failing to compile. Thus not all failures were baseline-only.

Blind merge conflict resolution also discarded parser regression groups. Recovery is in progress; no issue is newly certified complete by this map.

## Current evidence

- Executor and registry suites: 225 tests passed after correcting the final-bundled-option assertion; an additional registry collision regression was subsequently added.
- Parser numeric authoring parameters have been migrated to range records; lost parser coverage was restored without dropping the newer negatable-flag tests. Parser suite: 155 tests pass.
- Final full-project `dart analyze`: no issues found.
- Final `dart test --reporter expanded`: 994 passed, 7 skipped, 9 failed. All nine remaining failures are in `test/clix_process_test.dart`, each reporting `Bad state: Clix fixture did not exit.` These match the baseline failure category, but the full suite is NOT green and the underlying cause is not diagnosed.
- Recovery review: no concrete correctness findings; the owning registry-suite coverage gap was addressed with cross-family short-alias collision tests.
- The proposed `const class Alias` review fix was rejected by the analyzer and reverted. The original `final class const Alias` declaration is valid.
- Registry short-alias lookup now delegates to the shared syntax helper.
- Numeric positionals (12), deprecated alias warning delivery (16), and bounded stdin configuration (19) were not found during current code inspection; acceptance remains pending.
- Tickets 09, 17, 25, 26, and composed verification 27 still require substantive acceptance checks. No claims are made about unavailable checks.

## Session cleanup

Confirmed-finished review2 flags/scaffold and validation sessions were released through Orca, including output archival. Confirmed-finished syntax and ranges sessions were initially retained by Orca for user takeover, then explicitly closed after user authorization. Their worktrees, commits, and edits remain intact. Unfinished/unverified sessions remain open per the user's explicit choice.

## Source pointers

- Specs: [issues/](issues/)
- Ledger: [implementation.md](implementation.md)
- A release, version bump, tag, publish, worktree deletion, or branch deletion remains outside this effort.
