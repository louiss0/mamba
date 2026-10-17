# 18: Plain, width-aware help

Default production help now resolves color and width at the executor adapter:
`NO_COLOR` presence or nonterminal stdout means plain help; positive terminal
columns are used when available, with an 80-column fallback. Fake execution is
plain/80 and never consults the host. The CLI and scaffolded executable templates
already forward through `create()` and inherit this help-only policy.

Pass `helpPresentation: HelpPresentation(color: false, width: 72)` to `Executor`
for deterministic overrides. Either field may be omitted independently. Direct
`MambaHelpFormatter(presentation: ...)` use remains deterministic (color/80 when
omitted). Terminal hosts/tests can inject `create(helpCapabilities: resolver)`;
the snapshot includes stdout terminal status, environment, and optional columns.

`FormattedString`, `RequiredString`, and `OptionalString` accept plain text now.
Remove workarounds that add an ANSI escape just to satisfy their constructors.
Required and optional delimiter checks remain. Joining, heading, and description
fragment constructors accept `color: false`; formatter helper methods use the
formatter's presentation. No global Chalk or Clix configuration is changed.

Descriptions wrap at whitespace with authored line boundaries, lists, blank
lines and fenced/indented examples preserved. Grammar and long unbroken prose
tokens remain intact and can exceed the configured width. ANSI SGR sequences
have zero layout length; Unicode code points, not terminal-specific glyph cell
widths, are counted.

A supplied custom formatter still owns the complete result and overrides
`helpPresentation`. Delegating custom formatters should construct their delegate
with explicit presentation, and pass presentation to the superclass if using its
helpers. This ticket changes presentation only: it does not claim the separate
contract-complete help metadata work (ticket 17), or widget fallback guarantees.
