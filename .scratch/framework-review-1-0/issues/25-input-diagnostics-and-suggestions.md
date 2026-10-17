# 25: Improve input diagnostics and suggestion visibility

**What to build:** Make input failures actionable without suggesting hidden or unparseable spellings and without expanding the framework into a logging or general secret-redaction system.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] Include offered alternatives in invalid-choice diagnostics using actual declared choice spellings, including enum-owned custom spellings rather than source member names.
- [ ] Identify the offending input in conversion failures consistently, using the applicable long/dotted name or positional identity as appropriate.
- [ ] Exclude hidden inputs and hidden accessor subtrees from typo/prefix suggestions even though explicitly supplying them remains allowed.
- [ ] Suggest parseable dotted accessor leaves rather than accessor containers that cannot be supplied as inputs.
- [ ] Preserve applicable-input/override resolution and current exception/failure metadata boundaries. Do not turn a formatting improvement into validator-driven command routing.
- [ ] Preserve existing URL-safe displays/errors and do not add unnecessary raw-value disclosure when identifying an input. General secret detection and paragraph redaction remain deferred.
- [ ] Keep verbosity and dry-run as application-owned policies represented by prepared declarations, not framework-enforced logging/execution behavior.
- [ ] Add owning parser/suggestion regressions for hidden visibility, nested leaves, custom choices, and conversion attribution, and update diagnostic guidance.
