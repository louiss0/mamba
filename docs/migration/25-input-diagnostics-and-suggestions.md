# 25: Input diagnostics and suggestion visibility

Input conversion errors now identify the canonical long option name (even for
short-option supply), full dotted accessor path, or positional name. Invalid
choice errors list exact offered CLI spellings, including enum-owned
`MambaEnumValue.value` spellings. This applies to scalar/repeatable options,
group members, accessor leaves, positionals, and trailing choices. Numeric and
choice conversion errors do not echo the rejected value.

Prefix suggestions now advertise only visible applicable inputs. Hidden flags
and options are omitted; hidden accessor containers suppress all descendants.
Visible accessor containers contribute only parseable dotted leaves, not their
own unparseable names. Explicit hidden input supply remains accepted, and
compatible overrides still determine effective visibility, choices, and values.

This is a diagnostic-only change: token ownership, command routing, validation
order, exception types, and executor failure metadata remain unchanged. URL-safe
and path-safe input-only errors are preserved. No general secret detection or
paragraph-redaction facility is introduced. Prepared verbosity and dry-run
flags remain application-owned policies, not framework logging/execution modes.

Applications asserting exact parser error text should update their assertions:

```text
Invalid int value for --server.port: must be a signed decimal integer
Invalid choice for --format. Choose from: plain-text, wire-json.
Unknown flag or option --server.po. Did you mean --server.port?
```
