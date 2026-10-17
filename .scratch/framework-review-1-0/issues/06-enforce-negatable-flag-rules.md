# 06: Enforce negatable-flag declaration and occurrence rules

**What to build:** Make the distinction between literal flag names and generated negation predictable, rejecting invalid declaration pairs and contradictory explicit polarities without changing defaults or application-owned boolean semantics.

**Blocked by:** 04 — Reject invalid conflict declarations; 05 — Make all scaffolding setup flags positive-only.

**Status:** ready-for-agent

- [ ] Keep a standalone explicitly declared flag with a leading `no-` name legal and ordinary. Supplying a standalone boolean of that name reads true; its spelling alone neither inverts its value nor creates another spelling.
- [ ] Reject separately declared positive/opposite-name flags when both are applicable in the effective scope. Tell authors to use a single positive boolean declaration with negation enabled when they want both spellings. Preserve existing generated-spelling collision checks.
- [ ] For a negatable boolean, automatically reject an invocation containing both positive and generated negative occurrences, in either order. A short positive alias counts as positive, including in a bundle.
- [ ] Allow repeated occurrences of the same polarity. Defaults do not create an explicit occurrence or conflict.
- [ ] Reject author-written conflict endpoints/relationships that attempt to name the generated negative spelling; explain that positive/negative exclusion is automatic. Ordinary declared conflicts against the flag still apply to either explicit polarity.
- [ ] Reuse internal conflict handling with polarity-aware occurrence information rather than mutating caller-owned conflict maps or collapsing both polarities into an indistinguishable occurrence.
- [ ] Apply declaration and occurrence rules consistently with propagation and compatible overrides. Do not introduce a blanket leading-prefix ban or change unrelated command/value-option naming.
- [ ] Add focused registration, parser, alias/bundle, default, and override regressions in owning suites, and document the replacement of last-polarity-wins behavior.

## Settled distinction

A literal negative-looking name alone is allowed. A pair of separately declared opposite-name flags is invalid. Generated negative supply exists only when negation is explicitly enabled on the positive boolean declaration.
