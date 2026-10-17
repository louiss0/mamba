# 11: Represent numeric declaration bounds with range records

**What to build:** Give all existing numeric declaration families one consistent range configuration so numeric value bounds cannot collide with repeated positional cardinality.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] Replace separate numeric-bound authoring parameters with a parameter named `range`, represented by a record with named `min` and `max` bounds. Preserve integer versus decimal typing and unbounded behavior for an omitted range or absent bound.
- [ ] Apply the representation consistently to every existing numeric declaration family that supports bounds, including scalar/repeated options and accessor or grouped variants where applicable. Keep decimal `step` behavior unchanged.
- [ ] Preserve conversion syntax, finite-number requirements, inclusive/exclusive behavior as currently defined, range validity checks, step alignment, default validation, repeatable accumulation semantics, and retained-handle output types.
- [ ] Propagate numeric constraints into registry snapshots for every relevant declaration, including accessor leaves, so help and completion consumers can observe the actual enforced contract.
- [ ] Keep integration metadata field naming distinct from authoring syntax: do not gratuitously rename existing snapshot fields if their semantics remain appropriate.
- [ ] Migrate hidden implementation variants, repository callers, tests, examples, templates, and documentation in one coherent buildable change. Remove old separate bound-authoring parameters rather than retaining a permanent compatibility bridge.
- [ ] Add owning-suite tests for bounded, one-sided, unbounded, invalid, defaulted, repeated, accessor, and stepped decimal cases, together with metadata parity.
- [ ] Document the 1.0 migration and the distinction between numeric range bounds and positional `max` cardinality.

## Scope notes

Do not add numeric positionals here; the dependent feature uses this final representation. Do not introduce a range class, broaden numeric syntax, cap decimal completion enumeration, or start a benchmark project.
