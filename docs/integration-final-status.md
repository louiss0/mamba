# Framework review integration checkpoint

This is a verified integration checkpoint, **not completion of all 27 tickets**.
The starting baseline is `776efc89dce9860e14eea7e80c64a6787caa00b3`.

## Changes integrated onto main

| Commit | Integration |
| --- | --- |
| `cba969e` | Finish ticket 15's typed aliases: public export, typed registry snapshots, completion consumers, fixtures, registration/resolution tests, and corrected migration guide. Preserve the conflict-graph changes already on main. Fix the completion test's parsed-reader fixture to register its force declaration. |
| `ec97374` | Ticket 05: positive-only scaffolding flags, prompt/help regressions, terminal fixture, and migration documentation. |
| `c64eb0c` | Ticket 03: non-const context-key construction and identity/analyzer tests. Integrate ticket 20's JSON-shape tests into the owning stdin suite and its migration documentation. |
| `a88fb69` | Integrate missing ticket 02 regex regressions across public input/default seams; the implementation was already on main. |
| `b96c7f0` | Integrate ticket 23's filesystem overwrite/refusal tests in the completion command's owning suite; safe-delivery implementation was already on main. |
| `e097c3c` | Port ticket 10's worker cardinality change onto the current baseline: `times` becomes `max` across all current repeated positional families, snapshots, parser, help, completion records, fixtures, templates, and documentation. |

Worker diffs were integrated against their actual starting baseline, rather than
merging stale-base repository churn. The cardinality worker commit `5ea4c30`
was ported forward because it predates the current positional families.
Original source worktrees and audit files were retained.

## Verification

After the combined integrations:

- Full-repository `dart analyze`: **No issues found**.
- A single combined run of 15 focused suites: **839 tests passed**.
- Suites: `command`, `registry`, `parser`, `help_formatter`, `integrations`,
  `executor`, `executor_hooks`, `mamba`, `public_api`, `context`,
  `processed_standard_input`, `completion_command`, `mamba_cli`, `cli_maker`,
  and `clix_prompts` (all under `test/`, with `_test.dart` suffixes).
- The formerly failing preset filesystem writer test passes; no test was
  disabled to hide it. Its reader fixture had omitted `forceInput`.
- The complete repository test suite and terminal subprocess suite were not run
  at this checkpoint. Their verification remains separate from these results.

## Work not established as complete

The earlier version of this report overstated delivery and test results. In
particular, an isolated characterization test is not ticket 01's shared syntax
implementation; JSON typing is not ticket 19's bounded stdin; safe file delivery
is not ticket 24's PowerShell trailing-choice behavior; and an existing file
suffix helper does not prove tickets 13/25 complete.

Remaining feature work includes syntax tickets 01/07/08/09, negation rules 06,
numeric ranges/positionals 11/12, file suffix behavior 13, URL allowlists 14,
alias warning delivery 16, help work 17/18, bounded stdin 19, child/runtime
renames 21/22, PowerShell behavior 24, diagnostics 25, terminal guarantees 26,
and composed verification 27. Partial source/test edits in worktrees are not
counted as completed features.

The cardinality source worktree had an unresolved old-baseline merge at the
start of reconciliation. It was not merged wholesale into main or discarded.
The usable ticket 10 change is integrated on main as documented above.

No version bump, release, tag, publish, or push was performed.
