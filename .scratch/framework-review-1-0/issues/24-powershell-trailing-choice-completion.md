# 24: Align PowerShell trailing-choice completion with the parser

**What to build:** Make generated PowerShell completion honor the existing trailing-choice contract without reading a repeatability property the metadata never supplies.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] Reproduce the producer/dispatcher mismatch around trailing-choice repeatability with focused generated-output and executable shell coverage where supported.
- [ ] Remove the obsolete runtime dependency rather than adding unsupported repeatability metadata or changing parser cardinality to justify it.
- [ ] Offer the first declared trailing choice after the delimiter, using its actual choice spelling, and stop offering another after one choice has been supplied.
- [ ] Preserve normal raw variadic behavior, accepted command/option routing, literal safety, and repeated sourcing isolation.
- [ ] Keep optional trailing validation separate from ordinary positionals: trailing values do not fill positional declarations and remain raw strings at execution.
- [ ] Update affected generated fixtures and add owning integration-suite plus capability-aware PowerShell runtime regressions; explain any unavailable shell validation rather than claiming it ran.
- [ ] Keep shared decimal candidate caps, enumeration optimization, benchmarks, and unrelated alias-wide scalar suppression changes out of this ticket.
