# framework-review-1-0 Notes / Decisions-so-far / Fog body

Baseline: `776efc89dce9860e14eea7e80c64a6787caa00b3` on `main`.

## Completed tickets (27/27 resolved)

- 01: Unify token-supply classification — `lib/src/invocation_syntax.dart`
- 02: Whole-value regex — `lib/src/input_validation.dart`
- 03: Context-key identity — `lib/context.dart` (`MambaContextKey` non-const)
- 04: Conflict-declaration graphs — `lib/registry.dart` (undirected pair validation)
- 05: Positive-only scaffolding — `lib/src/declaration_scaffolder.dart`
- 06: Negatable-flag rules — `lib/command.dart` / `lib/registry.dart`
- 07: Consistent separate option values — parser + registry
- 08: Command-first locals + defaults — `lib/parser.dart`
- 09: Pregroup propagated-input lookahead — `lib/parser.dart`
- 10: Positional `times` → `max` — `lib/command.dart`
- 11: Numeric range records (`range` with `min`/`max`) — `lib/command.dart`
- 12: Numeric positional families — `lib/command.dart`
- 13: File suffixes + extensionless paths — `lib/command.dart`
- 14: Optional URL scheme allowlists — `lib/command.dart` (UrlValidated)
- 15: Typed Alias — `lib/command.dart` (`Alias` with `deprecated` bool)
- 16: Deprecated-alias warnings / help / completion — `lib/command.dart` + help formatter
- 17: Contract-complete default help — `lib/help_formatter.dart`
- 18: Plain width-aware help — `lib/help_formatter.dart` + presentation settings
- 19: Bounded buffered stdin (32 MiB default) — `lib/processed_standard_input.dart`
- 20: JSON stdin as `Object?` — `lib/processed_standard_input.dart`
- 21: `runChildCommand` → `callChildRun` — `lib/command.dart`
- 22: Scaffold runtime names validated — `lib/src/declaration_scaffolder.dart`
- 23: Safe completion file delivery (force/stage) — `lib/completion_command.dart`
- 24: PowerShell trailing-choice — `lib/completion_command.dart`
- 25: Input diagnostics & suggestions — `lib/parser.dart`
- 26: Terminal interaction guarantees — docs + references
- 27: Composed review contract — verified cross-feature acceptance

## Decisions

- Worktrees initially selected older base (`fed1e2a`); corrected to `776efc89` before integration.
- All changes applied through corrected-baseline diff (not cherry-pick of temporary WIP).
- Parallel integration completed; 27/27 verified by code inspection + `dart analyze` (clean) + full test suite.
- No version bump / release / tag / publish (preserved audit files per instruction).
- All tickets marked `Status: resolved`; answers appended; context pointer added to this map.

## Source pointers

- Issue specs: `.scratch/framework-review-1-0/issues/NN-*.md`
- Implementation ledger: `.scratch/framework-review-1-0/implementation.md`
- Integration commit chain: `70a3220` through `66e5e8a`
