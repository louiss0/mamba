# 09: Resolve pre-group propagated inputs without guessing

**What to build:** Accept propagated inputs before their declaring group when invocation syntax has one structural interpretation, and reject ambiguity instead of selecting a route by guesswork.

**Blocked by:** 08 — Enforce command-first local inputs and scoped defaults.

**Status:** ready-for-agent

- [ ] Recognize a group's propagated flags/options before its explicit command token, as well as between group/descendant tokens and after the selected descendant where applicable.
- [ ] Restrict lookahead to propagated inputs and their compatible effective overrides. Do not relax command-first placement for unrelated future local inputs or the explicit-ancestor boundary for default-child local inputs.
- [ ] Resolve command selection and value consumption as one structural interpretation using the shared supply rules. Each token has one owner, including when values resemble commands or aliases.
- [ ] Accept a unique structural interpretation; reject multiple interpretations before execution hooks, with actionable guidance to name the group first.
- [ ] Do not use content validators, default-value validity, numeric conversion success, or registration order to choose among structural interpretations.
- [ ] Allow unrelated branches to reuse names, even with different input kinds, rather than imposing global declaration uniqueness to avoid invocation ambiguity.
- [ ] Preserve compatible overrides and retained-handle reads, scope-by-scope defaults, canonical command paths, built-in controls, and the first `--` boundary.
- [ ] Keep selected explicit command-token identity available for accurate deprecated-alias warnings; option values that happen to spell aliases are not command uses.
- [ ] Add owning-suite regressions for leading propagated values/flags, sibling-branch arity ambiguity, aliases, overrides, defaults, delimiters, and zero double ownership. Document unique-versus-ambiguous behavior.

## Scope notes

Only the existing propagated flags/options surface is expanded syntactically. No propagated positionals, accessor/group registration families, benchmark program, or content-driven backtracking is introduced.
