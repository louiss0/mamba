# 02: Make regex validation truly whole-value

**What to build:** Make a declared regex accept a value whenever the expression can match the entire value, rather than requiring its first unconstrained match to happen to span the value. Explicit input and registration-time defaults must use the same semantics.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] Reproduce the semantic mismatch with focused regressions before changing the shared helper: the alternative pattern `a|ab` must accept the complete value `ab`, and lazy expressions must be able to expand to a whole-value match.
- [ ] Continue rejecting unmatched prefixes, suffixes, and trailing line content; a partial match is never sufficient.
- [ ] Preserve the supplied regex flags, including case sensitivity, multiline, dot-all, and Unicode behavior, without weakening the whole-value requirement.
- [ ] Apply the corrected semantics consistently to applicable named inputs, accessor/group members, positionals, optional trailing validators, and default validation.
- [ ] Keep validation separate from token ownership and positional allocation; no validator-driven backtracking between inputs is introduced.
- [ ] Add focused tests in each affected owning root-library suite, including explicit/default parity and newline cases. Update documentation that describes the matching contract.

## Scope notes

Keep the shared validation seam. This is a correctness fix, not a new regex language, regex optimization project, or change to the raw trailing-argument channel.
