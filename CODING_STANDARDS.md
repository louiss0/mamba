# Coding standards

Judgement calls that no mechanical check can enforce. Mechanical rules belong in the analyzer, the format gate, or CI — not here.

## Structural rewrites verify what they removed

When a rewrite spans a region of a file (extracting a method family, reordering sections, replacing everything between two anchors), do not trust the edit's success criteria to be "the target method looks right." A region rewrite can silently swallow neighboring declarations — in the manual-formatter refactor, replacing the span from `_options` to `_relationshipEntries` deleted seventeen unrelated methods because those methods are not adjacent in the file.

After any structural rewrite:

1. Compile or analyze before anything else — swallowed declarations surface as undefined references at the use sites.
2. Diff the result against the pre-rewrite source and account for **every** deleted line, not just the ones you intended to remove.
3. Prefer several anchored single-purpose edits over one large region replacement when the region boundaries are not tightly coupled to what you are changing.

The byte-exact golden tests caught this incident, but only after a compile failure cost a restore-from-HEAD detour. The cheap verification is the diff audit, done before running anything.
