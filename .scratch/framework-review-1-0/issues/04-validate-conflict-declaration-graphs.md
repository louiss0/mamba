# 04: Reject invalid conflict declarations

**What to build:** Catch malformed explicit-input conflict relationships at registration while preserving ordinary conflict graphs in which one input can conflict with several others.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] Treat each declared conflict as an undirected relationship for declaration validity.
- [ ] Reject self-conflicts, duplicate targets within a source list, and redundant reverse declarations of the same pair within one declaration map.
- [ ] Allow a name to participate in several distinct relationships, including appearing as both a source and a target. Do not require global uniqueness of endpoint names.
- [ ] Preserve checks for unknown or inapplicable endpoints and impossible relationships involving required inputs. Continue supporting applicable flags, value inputs, group members, and dotted accessor leaves under the existing endpoint contract.
- [ ] Preserve inherited relationships and compatible overrides by declaration identity. Distinguish invalid repetition inside an author's declaration map from normalization of internally combined relationships.
- [ ] Do not mutate caller-owned maps or lists, which may be const. Explain that a map cannot preserve duplicate keys already overwritten during its construction.
- [ ] Verify conflicts concern explicit input occurrences, not declaration defaults, and remain symmetric at invocation time without requiring both directions to be declared.
- [ ] Add registry/parser regressions in the owning suites and document the relationship-validity rules and 1.0 correction.
