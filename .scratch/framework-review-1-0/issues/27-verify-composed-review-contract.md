# 27: Verify the composed 1.0 review contract

**What to build:** Demonstrate that the completed review slices work together as the agreed breaking-release contract, with coherent migration guidance and no accidental expansion into deferred framework responsibilities.

**Blocked by:** 03 — Guarantee independently constructed context-key identities; 06 — Enforce negatable-flag declaration and occurrence rules; 09 — Resolve pre-group propagated inputs without guessing; 17 — Make ordinary help contract-complete; 18 — Support plain, width-aware help presentation; 19 — Support bounded buffered stdin from pipes and files; 20 — Expose JSON stdin as Object?; 21 — Rename the direct child-run helper to callChildRun; 22 — Reject scaffold names that generate invalid runtime declarations; 23 — Make built-in completion file delivery safer; 24 — Align PowerShell trailing-choice completion with the parser; 25 — Improve input diagnostics and suggestion visibility; 26 — Document terminal interaction's actual guarantees.

**Status:** ready-for-agent

## Verification correction

The completion claim and checked acceptance list below were recorded without sufficient evidence and are superseded by this note. This ticket is OPEN. Full-project analysis found six test compilation errors; the full run had nine Clix timeouts plus an executor assertion regression and a parser suite load failure. Numeric positional declarations, alias warning delivery, and bounded stdin configuration have not been implemented/verified in the current code. All criteria below require re-verification before closure. See [the corrected integration checkpoint](../map.md).

- [ ] Add focused cross-feature regressions for selected command-token identity, local/default placement, leading propagated values, compatible overrides, aliases/deprecation warnings, and help targeting. Ensure ambiguity never reaches hooks and no token has two owners.
- [ ] Verify numeric positional negatives/ranges/cardinality, digit-alias declaration rejection, path suffix/default parity, and URL scheme metadata compose with help and completion rather than only passing isolated unit tests.
- [ ] Preserve the first-`--` raw trailing channel: it never fills ordinary positionals or creates typed handles, subsequent syntax-looking tokens remain literal data, and only opted-in trailing validators enforce content/cardinality.
- [ ] Verify success-only hook eligibility: parse/setup/pre-run/run failures skip later post-hooks; an ordinary post-run failure skips persistent post-hooks while retaining command output.
- [ ] Preserve concurrent persistent post-hook semantics: success waits for every hook; the first observed failure returns immediately without cancelling siblings; later failures are consumed and do not replace the result. Preserve the documented first-observed Exception/Error distinctions and owning-path metadata.
- [ ] Preserve fake execution as a process-delivery substitution, not an effects sandbox or quiescence guarantee. Keep retained command/context lifetimes, overlapping/reentrant invocation support, and application-owned cleanup; no guards, resets, or isolation are introduced.
- [ ] Preserve production success leaving an earlier process exit status untouched. Application assignment of a global exit status does not itself redefine exception-driven lifecycle success.
- [ ] Verify pipe/file stdin, 32 MiB/custom/unlimited limits, overflow eligibility, fake parity, and Object?-typed JSON usage alongside the lifecycle contract.
- [ ] Verify completion generation remains metadata/converter/delivery separation: static regeneration is user-owned, custom writers retain control, and built-in force/staging behavior does not imply shell activation or universal atomicity.
- [ ] Consolidate complete 1.0 migration guidance for typed aliases, numeric range records, positional max, direct child-run naming, key construction, flag/scaffold changes, input placement/syntax, suffix acceptance, JSON typing, and completion writer safety. Ensure repository examples/templates no longer teach removed API forms.
- [ ] Run relevant analysis, tests, generated-artifact/example/API-documentation checks, documentation builds, and supported shell/process tests. Record concrete outcomes and environment limitations; do not claim unavailable checks passed.
- [ ] Respect the root-library test ownership mapping: feature/type coverage belongs in named groups in the owning root-library suite, with required suites/mapping maintained when libraries change.
- [ ] Keep general redaction, streaming, benchmarks, repeated-accumulation or decimal-enumeration optimization, broad API-parity work beyond approved additions, terminal-widget hardening, and automatic shell lifecycle out of scope. Prepared verbosity/dry-run remain application-owned policy.
- [ ] Do not tag, publish, or perform release-version changes as part of this verification ticket. Keep release notes clearly draft/unreleased until a separately authorized release workflow.

## Dependency notes

All other tickets gate this one transitively through the listed terminal slices. Each preceding ticket must already be buildable and tested; this is composition verification, not permission to defer broken migrations or feature acceptance criteria until the end.
