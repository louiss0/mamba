# Shared token-supply classification (01)

This internal, behavior-preserving prefactor shares structural spelling, first-equals splitting, accessor lookup, negative-number supply, bundle restrictions, and token-length rules between parsing and command/default/control scanning. No application-facing migration is required.

Existing syntax remains unchanged in this ticket: a bundled value option must be final and use equals-attached supply, and a separate dash-leading string remains unsupported except for numeric supply. This does **not** fix the reported future-local command/value double-ownership risk; placement and expanded supply are separate follow-up changes. Classification does not execute content validators or application effects.
