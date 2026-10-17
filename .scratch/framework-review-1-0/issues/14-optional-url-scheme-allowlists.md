# 14: Add optional URL scheme allowlists

**What to build:** Let application authors constrain URL inputs to selected schemes without changing the framework's generic hosted-URL model or safe display behavior.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] Add optional `allowedSchemes` configuration consistently across scalar/repeated URL options and positionals, including required, optional, defaulted, and prepared forms where applicable.
- [ ] An omitted allowlist preserves acceptance of any syntactically valid hosted scheme. A supplied list must be nonempty and contain valid scheme names, not full URLs.
- [ ] Compare schemes case-insensitively while preserving the original accepted URL text and existing exact-original equality/uniqueness behavior.
- [ ] Apply the declaration restriction to explicit values and already-parsed URL defaults; validate incompatible defaults at registration.
- [ ] Expose the declared restriction through immutable registry snapshots for help and integration consumers without mutating caller-owned configuration.
- [ ] Preserve explicit scheme plus nonempty host requirements, current host/port validation, `UrlValue` outputs, and redacted automatic display/errors. Do not expose rejected full URLs in new scheme diagnostics.
- [ ] Do not default to HTTP/HTTPS, require an allowlist on every declaration, add hostless URI support, or introduce network reachability/host policy.
- [ ] Add owning-suite tests for omission, case variants, custom hosted schemes, invalid/empty allowlists, disallowed explicit/default values, repeated forms, and metadata; document the new authoring contract.
