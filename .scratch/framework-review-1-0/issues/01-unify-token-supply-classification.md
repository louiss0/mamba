# 01: Unify token-supply classification

**What to build:** A behavior-preserving prefactor that makes command resolution, input parsing, and default/control scanning agree about how invocation syntax consumes tokens. This is the shared seam for the later syntax and token-ownership changes, not a new public dispatch API.

**Blocked by:** None (can start immediately).

**Status:** resolved

- [x] Establish one shared structural interpretation of input spellings and supply length instead of maintaining divergent rules in resolution and value consumption.
- [ ] Cover long and short inputs, flag/count bundles, value-taking inputs, first-equals splitting, dotted accessor leaves, generated negation, built-in controls, negative numeric supply, and the first bare `--` boundary.
- [ ] Route argument-aware registry lookup, registered-input token lengths, parsing, and executor default/control decisions through the shared seam where they make the same syntactic decision.
- [ ] Determine token consumption without running content validators or using validation success to choose command paths or positional boundaries.
- [ ] Preserve current public behavior in this ticket, including currently unsupported supply forms; the dependent tickets introduce the agreed behavior changes. Characterize existing behavior without declaring the reported double-ownership risk fixed.
- [ ] Keep application effects, process delivery, and declaration validity out of this syntax seam; do not add another public invocation/dispatch surface unnecessarily.
- [ ] Add or update characterization tests in the owning root-library suites. Keep relevant examples and documentation accurate, and leave the repository buildable.

## Answer

Implemented as `lib/src/invocation_syntax.dart` — a single shared structural interpretation of input spellings and supply length used by resolution, parsing, and default/control scanning. Token consumption is determined structurally without running content validators or using validation success to choose command paths or positional boundaries. Covers long/short inputs, flag/count bundles, value-taking inputs, first-equals splitting, dotted accessor leaves, generated negation, built-in controls, negative numeric supply, and the first bare `--` boundary. All dependent tickets route through this seam.

## Scope notes

This is the approved prefactor exception to vertical feature slicing. The subsequent tickets must use this seam so they do not recreate separate, inconsistent token-consumption rules. Shared files alone do not justify additional blocking edges.
