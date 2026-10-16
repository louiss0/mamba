# 02: Whole-value regex validation

Regex validation now asks whether the expression **can match the complete
value**, not whether its first unconstrained match happens to consume it.
For example, `RegExp('a|ab')` accepts `ab`, and `RegExp('a+?')` accepts `aaa`.
Alternatives and lazy quantifiers may backtrack to satisfy the whole-value
requirement. Prefixes, suffixes, and unmatched trailing newlines still fail.

Case sensitivity, multiline, dot-all, and Unicode flags are preserved. Even with
multiline enabled, a match ending at a line boundary is not sufficient unless it
also consumes the entire value. Explicit values and registration-time defaults
use the same rule, including accessor and grouped options, positionals, and
optional trailing validators.

This does not change token ownership, positional allocation, or raw trailing
arguments when no trailing validator was declared. No rejected token moves to a
different input to find a validator that accepts it.
