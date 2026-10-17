# 10: Rename repeated positional cardinality to max

**What to build:** Make repeated positional declarations and metadata say maximum explicitly, replacing the misleading count name without changing how tokens are allocated or validated.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] Replace repeated positional `times` configuration and cardinality metadata with `max` across every existing public family and its required, optional, defaulted, and repeated variants where applicable.
- [ ] Migrate the repeated-positional interface, registry snapshots/manual record construction, parser allocation, help, integrations, fixtures, exports, examples, templates, and documentation as one buildable change.
- [ ] Keep the maximum positive and finite, with declaration validity checked at registration. Preserve const-friendly construction and caller-owned configuration retention contracts.
- [ ] Preserve required repetition's minimum of one, optional omission behavior, default-list constraints, immutable parsed lists, uniqueness rules, and token reservation for following required positionals.
- [ ] Continue validating assigned values rather than shifting them to another positional when content validation fails. Do not add exact arity or unbounded positional repetition.
- [ ] Remove the old public authoring/metadata spelling by completion; no permanent compatibility alias or dual record schema is required for 1.0.
- [ ] Add or update owning-suite coverage for constructor/factory forms, invalid maxima, maximum-not-exact behavior, reservation, defaults, help, and snapshot/completion cardinality. Document the breaking migration and update domain terminology.

## Scope notes

This coordinated migration is bounded enough for one fresh implementation context. Numeric value bounds are a separate range-record change; repeated positional `max` always means token count.
