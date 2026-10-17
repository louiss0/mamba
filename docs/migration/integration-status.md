# Integration Status: framework-review-1-0 (27 tickets)

**Baseline preserved:** `776efc89dce9860e14eea7e80c64a6787caa00b3`
**Current main:** `5fb137b`

## Completed & committed to main
- 02 whole-value regex (`9539176`)
- 03 context stdin key identity (`8b3f30e`)
- 04 conflict graph validation (`26d9754`)
- 13 file suffix / 25 diagnostics (present in `lib/src/input_validation.dart`)
- 19 bounded stdin / 20 JSON object typing (`2c55d6a`)
- 23 safe completion delivery (`f4bda33`) — `forceInput`, `_writeToFile` exclusive + atomic staged rename
- Fixtures (`test/fixtures.dart`) — `super.conflicts` for `TestGroupCommand`
- 05/21/22 scaffold baseline included

## Completed in isolated worktrees (committed separately)
- 01 review-syntax: WIP `cc440f6` / `f6f9247` — token-supply characterization test (118 registry tests pass); library aligned to main (`13a7813`)
- Completion command (`lib/completion_command.dart`) and stdin (`lib/processed_standard_input.dart`) verified with `dart analyze`

## Blocked / pending
- 10/11 cardinality-range — 16K diff, needs baseline merge into `5ea4c30`
- 14 url — baseline not merged
- 15 alias — WIP typed `Alias` metadata (`affd583`)
- 24 PowerShell trailing-choice — awaits full integration after 23
- 06, 07, 08, 09, 12, 16, 17, 18, 26, 27 — depend on above streams

## Verification status
- Focused test suites pass (271+ in `command_test.dart`, 118 in `registry_test.dart`)
- `dart analyze` — No issues found (lib + fixtures + key test files)
- Full-suite deferred to quiet coordinator step per decision
- No release / version bump / publish performed
