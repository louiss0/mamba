# 12: Add complete numeric positional families

**What to build:** Let commands read typed integer and decimal positionals directly, with the same numeric validation contract as named inputs and usable bare-negative syntax.

**Blocked by:** 08 — Enforce command-first local inputs and scoped defaults; 10 — Rename repeated positional cardinality to max; 11 — Represent numeric declaration bounds with range records.

**Status:** ready-for-agent

- [ ] Provide integer and decimal positional declarations in required, optional, defaulted, and bounded repeated forms, with consistent exports and retained-handle reads.
- [ ] Use `range` for value bounds, decimal `step` where supported, and repeated positional `max` for token count. Reuse named numeric conversion, finite-value, range, step, and default-validation semantics.
- [ ] Recognize negative numeric spellings as positional candidates without interpreting successful content validation as a boundary finder. Support the corresponding numeric lexical syntax rather than treating an arbitrary dash-leading filename as numeric.
- [ ] Reject digit short aliases applicable in a scope with numeric positionals at registration. Keep digit aliases valid in other scopes and leave letter aliases unchanged.
- [ ] Preserve structural allocation, reservation for later required positionals, optional/defaulted omission, immutable repeated outputs, uniqueness where offered, and failure on an invalid assigned value without reallocation.
- [ ] Carry numeric type/range/step/cardinality metadata through snapshots and existing help/completion consumers. Keep every offered numeric completion candidate declaration-acceptable without adding the deferred enumeration optimization.
- [ ] Preserve the raw trailing-argument boundary: values after `--` never satisfy these declarations.
- [ ] Add owning-suite coverage for each family/form, negative values, malformed numbers, limits/steps, defaults, repetition/reservation, digit-alias registration conflicts, help, and integration metadata.
- [ ] Add author-facing examples and API documentation; maintain the root-library test ownership mapping if new root libraries are introduced.

## Scope notes

This feature does not require pre-group propagated lookahead to finish first and does not add propagated positional schemas or validator-driven parsing.
