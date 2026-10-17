# 17: Make ordinary help contract-complete

**What to build:** Let ordinary help explain the user-facing declaration contract already known to the framework, including the newly approved numeric, path, URL, alias, and default-routing semantics, without requiring another detailed-help mode.

**Blocked by:** 12 — Add complete numeric positional families; 13 — Enforce file suffixes and permit extensionless files; 14 — Add optional URL scheme allowlists; 16 — Make deprecated aliases observable without encouraging use.

**Status:** ready-for-agent

- [ ] Render compact, clear usage and appropriate Arguments, named-input, and Commands sections, including individual positional descriptions and the separate raw trailing channel when described.
- [ ] Surface accepted user-facing types/choices, requiredness, scalar/repeated cardinality, uniqueness, numeric ranges/steps, enforced suffixes, and URL scheme restrictions where declared.
- [ ] Show ordinary default values automatically, preserving existing URL redaction and proper choice spellings. Do not add a formatter opt-in requirement or pretend generic secret detection exists.
- [ ] Surface explicit-occurrence conflicts and paired/selected relationships in a way consistent with their declaration semantics; defaults do not activate conflicts.
- [ ] Display command aliases with deprecation markers and canonical default routes for root/group scopes. Preserve explicit-scope help rather than silently rendering only the default leaf.
- [ ] Show applicable propagated inputs and effective compatible overrides without advertising hidden inputs or hidden accessor subtrees. Render parseable dotted leaves, not accessor containers as usable inputs.
- [ ] Keep raw regex source, implementation metadata, and unregistered prepared flags out of normal help. Verbosity and dry-run declarations do not imply an enforced logging/execution policy.
- [ ] Preserve the replaceable formatter boundary and compose with explicit/automatic presentation settings when those are available; avoid a second competing rendering policy.
- [ ] Add owning-suite help regressions for root/group/leaf scopes, defaults, numeric forms, relationships, alias deprecation, inherited overrides, hidden inputs, and URL-safe display. Update authoring/custom-formatter guidance.

## Scope notes

Actual non-URL defaults may contain sensitive values; automatic default printing is an explicit user decision. General redaction, regex dumping, and a new detailed-help control remain out of scope.
