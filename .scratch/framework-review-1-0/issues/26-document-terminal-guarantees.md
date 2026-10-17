# 26: Document terminal interaction's actual guarantees

**What to build:** Give application authors accurate expectations about Mamba's thin terminal adapters and directly exposed Clix functionality, without adding the terminal-widget hardening explicitly deferred from this release.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] Document the boundary between Mamba-owned component/scaffolding policy and directly re-exported Clix widgets, identifying the dependency versions whose behavior was source-checked.
- [ ] Explain that injected IO/theme seams and numbered line-based interaction do not establish append-only output, escape-free nonterminal fallback, or screen-reader certification.
- [ ] Explain the inspected color behavior: Clix does not automatically honor `NO_COLOR` or cleanly disable cursor rewriting/animation for nonterminals, and Chalk's manual color disabling is not automatic environment policy.
- [ ] Describe password behavior accurately: hidden input rather than configurable visible masking, real-stdin input despite injected output IO, and the observed terminal-mode/EOF limitations. Do not promise unconditional restoration.
- [ ] Describe independent-spinner output/cursor coordination limits; scoped finally cleanup does not imply process-termination or concurrent-terminal ownership guarantees.
- [ ] Explain existing prompt EOF behavior and supported piped answers without silently changing prompting policy or claiming every noninteractive stream is rejected.
- [ ] Keep this documentation distinct from the separate help-presentation feature, whose own ticket documents automatic help behavior. Do not imply its settings automatically wrap every Clix API.
- [ ] Verify statements against installed dependency sources and applicable documentation checks. Avoid unsupported accessibility/terminal-compatibility guarantees.
- [ ] Do not implement UI fallback adapters, upstream password fixes, spinner serialization, dependency replacement, or global color-state mutation in this ticket.
