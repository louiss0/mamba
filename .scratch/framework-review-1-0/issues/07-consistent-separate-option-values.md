# 07: Support consistent separate option values

**What to build:** Let option values use the agreed separate-token syntax consistently, including the final member of a short bundle and dash-leading strings, without swallowing recognized inputs or parser controls.

**Blocked by:** 01 — Unify token-supply classification.

**Status:** ready-for-agent

- [ ] Continue accepting separate and equals-attached values for standalone short/long value options, preserving first-equals splitting and valid empty inline strings.
- [ ] Accept a separate value after a short bundle when its value-taking option is last: the bundle's final option behaves like its standalone form. Keep equals-attached bundled supply working.
- [ ] Continue rejecting compact short attached-value syntax and bundles that place further short options after a value-taking option.
- [ ] Accept an unrecognized dash-leading string as a separate value, subject to the declaration's normal content validation.
- [ ] Protect recognized applicable input spellings, recognizable flag/control bundles, built-in help/version, and bare `--` from being swallowed as separate values. Report a missing value and explain equals-attached literal supply where useful.
- [ ] Preserve inline literal supply even when its value text resembles a recognized flag or control. Continue supporting numeric negative values under the same shared ownership rules.
- [ ] Make resolution, input-length helpers, parsing, and default/control scanning use the same expanded supply grammar, without validator-driven route selection.
- [ ] Add owning-suite regressions for standalone/bundled forms, recognized versus unrecognized dash-leading strings, controls, delimiters, and values containing additional equals signs. Update syntax documentation.

## Scope notes

This does not add typed trailing handles or treat `--` as a positional escape. Command placement and propagated lookahead are handled by the dependent ownership tickets.
