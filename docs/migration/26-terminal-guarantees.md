# 26: Terminal interaction's actual guarantees

This is a documentation clarification, not a widget behavior change. Read the
[terminal guarantees guide](../src/content/docs/guides/terminal-guarantees.md)
and the [source audit and verification record](26-terminal-verification.md).
The inspected dependencies are Clix 1.2.0 and chalkdart 3.1.0.

When migrating terminal interactions:

- Keep the distinction between Mamba's numbered selector/directory adapters,
  generated async component wrappers, setup EOF policy, and directly exported
  Clix widgets. Injected I/O/theme and line input do not promise append-only,
  escape-free, or certified screen-reader behavior.
- Do not assume `NO_COLOR`, nonterminal output, or `HelpPresentation(color:
  false)` disables Clix colors, cursor rewriting, or animation. Chalk's manual
  instance-level color control is not environment detection and does not
  control Clix. Ticket [18](18-help-presentation.md) covers automatic **help**
  presentation only.
- Clix `Password` hides input rather than displaying configurable mask
  characters. It reads real stdin despite injected output I/O, sets terminal
  modes before its `try`, resets modes to `true` rather than saved values, and
  does not handle byte EOF. Do not rely on unconditional terminal restoration
  or use this as a general piped-secret reader.
- Scope progress with `whileRunning` for normal work completion/error cleanup,
  but serialize independent spinners, logs, and prompts yourself. Its `finally`
  is not shared terminal ownership or process-termination cleanup.
- Preserve valid piped-answer workflows. `mamba create` rejects EOF at an
  unanswered setup step, but accepts actual piped lines and blank-line defaults.
  Its positive setup flags skip their own steps. Direct Clix `ConsoleIO` instead
  turns EOF into a blank answer, which may select defaults, cancel a Mamba
  adapter, or cause a rejecting validator to retry indefinitely.

Applications requiring stricter automation, secret-input, or output guarantees
must own that policy. This ticket adds no fallback adapter, password patch,
spinner serialization, dependency replacement, or global color-state mutation.
