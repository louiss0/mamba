# 21: Rename the direct child-run helper to callChildRun

**What to build:** Make the low-level descendant-call API's name accurately describe its limited behavior, leaving complete dispatch exclusively with the executor.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] Rename `runChildCommand` to `callChildRun` and migrate group default-run delegation and every repository caller/example in the same buildable change.
- [ ] Preserve group-relative nested path lookup, accepted command aliases, invalid/empty-path errors, supplied value-reader reuse, raw trailing-argument reuse, and returned output behavior.
- [ ] Keep the method a direct call of the selected descendant's run behavior: no fresh parsing, child-specific input reader construction, child hooks, or process-delivery connection.
- [ ] Preserve complete executor-driven root/group default routing and its normal lifecycle; do not turn direct group calls into another dispatch mechanism.
- [ ] Remove the old public helper name for 1.0 rather than leaving a permanent compatibility alias.
- [ ] Add or update owning-suite tests demonstrating direct calls versus executor execution, including alias and nested-default behavior, and document the migration and responsibility boundary.

## Scope notes

This is a bounded API rename. It is independent of the typed-Alias migration; integrate whichever representation is current without inventing an otherwise unnecessary blocking edge.
