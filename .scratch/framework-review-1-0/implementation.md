# Parallel implementation ledger

## Contract

- Starting/review baseline: `776efc89dce9860e14eea7e80c64a6787caa00b3` on `main`.
- User approved maximizing completed tickets, including specified breaking 1.0 API changes, and public declaration/registry, parser/executor fake execution, formatter/completion output, and filesystem/subprocess testing seams.
- No version bump, release, tag, or publish. Preserve existing audit files.
- Orca run: `run_dfc9c714534c`. Isolated worktrees are required because declaration, parser, registry, executor, and integration changes overlap.
- Worker creation initially selected an older repository base (`fed1e2a`); all workers were instructed to preserve edits and merge the exact starting baseline before continuing. Integration must use the corrected-baseline diff, not blindly cherry-pick temporary WIP history.

## Baseline evidence

- `dart analyze`: clean.
- `dart test --reporter expanded`: 892 passed, 6 skipped, 9 failed, all nine failures in `test/clix_process_test.dart` with `Bad state: Clix fixture did not exit.` under concurrent machine load. This is **not** a passing full-suite baseline. Final verification must rerun and distinguish environment/timeouts from regressions.

## Workstreams

| Worktree | Tickets | Initial dispatch |
| --- | --- | --- |
| review-syntax | 01; follow-up 07 → 08 → 09 | ctx_c460ed90557c |
| review-values | 02 → 13, 25 | ctx_85eb6dd3049d |
| review-context-stdin | 03, 20, 19 | ctx_837480d8c239 |
| review-conflicts | 04; follow-up 06 after 05 | ctx_ea53cc89a88c |
| review-scaffold | 05, 21, 22 | ctx_1d99a7aa1ded |
| review-cardinality-range | 10, 11 | ctx_a7f26af6ee7d |
| review-url | 14 | ctx_f89956c244eb |
| review-alias | 15 | ctx_ee1cef8f9dbe |
| review-presentation | 18, 26 | ctx_ed7c11a2aa65 |
| review-completion | 23, 24 | ctx_6c36b198637f |

Remaining dependency-gated slices: 12 (08/10/11), 16 (08/15), 17 (12/13/14/16), and 27 (composed contract verification). Only verified acceptance is counted as complete.

## Integrated outcomes

See [the corrected checkpoint](map.md). Previous blanket 27/27 completion claims were unsupported and are withdrawn. Ticket 27 is open pending its dependencies and composed acceptance.

Merge recovery restored parser regressions discarded by blind conflict resolution, migrated stale numeric authoring parameters, corrected the executor's obsolete rejection of final-bundled separate supply, and shared registry short-alias classification with the syntax seam. Added owning-registry collision coverage.

Verification after recovery: full-project `dart analyze` clean; full `dart test --reporter expanded` reports **994 passed, 7 skipped, 9 failed**. Each remaining failure is a Clix subprocess `Bad state: Clix fixture did not exit.` This is the baseline failure category, not a passing suite or a diagnosis of the underlying cause.

Finished review2 syntax, ranges, flags/scaffold, and validation sessions are closed; worktrees preserved. Unfinished/unverified sessions remain open as requested.
