# 03: Guarantee independently constructed context-key identities

**What to build:** Ensure separately constructed context keys represent separate state slots, even when their generic types match. Intentionally reusing one retained key must continue to access the same slot.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] Reproduce the fieldless const-constructor canonicalization risk with an identity-focused regression.
- [ ] Remove the construction path that allows independently declared context keys to canonicalize into the same identity. Do not replace identity semantics with type-based or structural equality.
- [ ] Verify two independently constructed same-type keys can store and retrieve different values, and that reusing one key preserves its slot.
- [ ] Preserve existing typed reads, writes, missing-key behavior, and mutable/read-only context boundaries.
- [ ] Migrate const-key examples and repository consumers to intentionally retained non-const keys, and explain the 1.0 construction change.
- [ ] Add regression coverage in the owning context test suite and keep the repository buildable.

## Scope notes

This fixes key identity, not invocation isolation. Context lifetime remains shared according to executor configuration; no snapshots, invocation guards, dependency container, or automatic state reset are added.
