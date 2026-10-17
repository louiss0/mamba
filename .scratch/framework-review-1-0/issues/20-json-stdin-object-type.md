# 20: Expose JSON stdin as Object?

**What to build:** Make the buffered stdin JSON getter an explicitly unvalidated value boundary, requiring callers to inspect or validate its shape rather than relying on unchecked dynamic operations.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] Change the public JSON getter's return type from dynamic to `Object?`, preserving its ability to return an object, list, scalar, or null.
- [ ] Keep UTF-8 decoding strict and preserve JSON/UTF-8 format exceptions. Binary and non-UTF-8 callers still use raw bytes.
- [ ] Keep text/JSON decoding lazy and performed on each access. Do not add caching, deep-freezing, or a shared mutable decoded-value lifetime.
- [ ] Preserve the existing supplied-byte retention contract rather than adding an unrelated copying/immutability change.
- [ ] Leave application schema validation application-owned; do not add a schema dependency, typed-decoding framework, or general redaction mechanism.
- [ ] Migrate repository examples and callers to explicit type inspection/validation and document the 1.0 typing change.
- [ ] Add decoder and public-type regressions in the owning processed-input suite, creating/consolidating the required suite if its existing tests live elsewhere.
