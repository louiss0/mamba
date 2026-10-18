---
title: Terminal interaction guarantees
description: Understand Mamba's terminal adapters, exposed Clix widgets, and automation limits.
sidebar:
  order: 5
---

Mamba's terminal support is a thin integration with Clix, not a terminal-widget
hardening layer. Use the [prompts guide](../prompts/) for examples; use this
page to decide which interactions are appropriate for your application.

## Who owns which behavior?

| Surface | Owner and scope |
| --- | --- |
| `ClixInput` | Alias for Clix's `Input`, renamed to avoid Mamba's typed `Input` declaration. |
| `ClixSelector`, `ClixDirectoryPicker` | Mamba adapters: numbered choices, text filtering, and blank-line cancellation, built on Clix line input. Generated selector/picker components use these instead of raw-key menus. |
| Generated component classes | Mamba scaffolding: an async `render()` wrapper, not a separate terminal runtime. |
| `Spinner.whileRunning(work)` | Mamba extension: returns the work result, completes on success, reports failure and rethrows on error, and calls `stop()` in `finally`. |
| `mamba create` setup confirmations | Mamba policy: line-based Clix confirmations with EOF-checking default I/O. |
| `Password`, native `Select`, `Search`, `Spinner`, and other Clix exports | Direct dependency APIs, not automatically wrapped by Mamba's adapters or help policy. |

`Prompt.interact(io, theme)` allows explicit `CliIO` and `CliTheme` injection.
This is useful for testing line-based prompts and controlling their styling.
It does **not** mean that every widget routes every effect through that I/O:
passwords and raw-key selection read real process stdin, and `Spinner` writes
directly to process stdout.

Numbered, line-based interaction avoids raw arrow-key input in Mamba's selector
and directory picker. It does not establish append-only output, an escape-free
nonterminal fallback, or screen-reader certification. No accessibility or
all-terminal compatibility guarantee follows from these seams.

## Color, cursor rewriting, and nonterminals

In the source-checked Clix version, `CliColor` constructs ANSI color sequences
directly. Clix does not automatically honor `NO_COLOR`. Although `ConsoleIO`
exposes `isTTY` (based on **stdin** terminal status), the inspected prompt and
spinner paths do not use it to switch to a plain, nonanimated renderer.

In particular, both `ClixInput` and `Confirm` write a cursor-up/clear-line
sequence (`ESC[1A ESC[2K`) before displaying a styled confirmation. Mamba's
line-based selectors and pickers inherit that behavior through `ClixInput`.
A plain theme can remove theme styling, but not those hard-coded cursor
operations. Redirecting output or injecting I/O with `isTTY == false` does not
make those prompts append-only or escape-free.

Chalk is separately re-exported. Chalk's manual level control, such as an
application-owned `Chalk.instance(level: 0)`, disables that instance's generated
styling; it is not automatic environment policy, does not strip pre-existing
escapes, and does not disable Clix's independent color/cursor output. Mamba does
not mutate global Chalk or Clix state to implement a widget fallback.

### Automatic help presentation is separate

Mamba's default help through `Executor.create()` **does** select plain output
when stdout is not a terminal or `NO_COLOR` is present (even empty), and resolves
prose width from terminal capabilities with an 80-column fallback.
`Executor.fake()` defaults to plain/80. Explicit `HelpPresentation` settings
can override color and width independently; a custom help formatter owns its
own output. See [help presentation](../help-formatter/#plain-color-and-width).

Those are **help-only** settings. They do not wrap every Clix API, sanitize
command output, change passwords or spinners, or set a global color policy.

## Password input: hidden, not visibly masked

Clix `Password` disables echo: it does not display an asterisk (or a configurable
mask character) for each entered character. Its injected `CliIO` receives the
prompt, errors, and final newline, but input is taken with real
`stdin.readByteSync()`, not `io.readLine()`. Injecting scripted I/O is therefore
not enough to supply a password or isolate terminal-mode effects.

The inspected implementation has important limitations:

- It sets `stdin.echoMode = false` and `stdin.lineMode = false` **before**
  entering its `try` block. It does not save the previous settings. A failure
  during mode setup, including unsupported nonterminal operations, is not
  covered by its cleanup block.
- Its `finally` sets echo and line modes to `true`; this is an attempted reset
  to those values, not restoration of the caller's previous terminal state.
  Cleanup itself can fail. There is no unconditional restoration guarantee.
- The byte loop ends on CR or LF, handles backspace, and accepts printable ASCII
  bytes 32–126. It is not a general Unicode text-input implementation.
- EOF (`readByteSync()` returning `-1`) is not handled as cancellation or an
  error. If execution reaches that loop at EOF, it can keep looping rather
  than return and reach `finally`.

Do not treat this widget as a safe piped-secret reader, or infer signal/process
termination cleanup from the presence of `finally`. Applications needing other
secret-input or terminal-restoration guarantees must provide their own policy;
Mamba does not patch this upstream implementation.

## Spinners do not coordinate terminal ownership

Clix `Spinner` starts in its constructor, hides the cursor, and uses a periodic
timer to clear/rewrite the current stdout line. It does not automatically stop
animating for nonterminals or `NO_COLOR`. `SpinnerType.line` changes the animation
frames to ASCII, not the cursor controls or final status symbols/colors. A
custom logger handles final status messages, not the spinner's direct stdout
animation.

`whileRunning` scopes cleanup to the awaited work returning or throwing. It
calls `stop()` in `finally`, but does not install process-exit/signal handlers,
stop work that never settles, or guarantee cleanup after forced termination.

Independent spinners have independent timers and cursor show/hide operations;
Mamba adds no serialization, shared output lock, or cursor reference counting.
One spinner can overwrite another's line, and stopping one can show the cursor
while another still runs. Ordinary logs and prompts can also interfere with an
active spinner. Serialize terminal interactions in application code, and avoid
starting spinners when producing machine-readable output.

## EOF and piped answers

Nonterminal input is not universally rejected. The behavior depends on which
I/O and prompt you use:

| Path | EOF and piped-input behavior |
| --- | --- |
| Direct Clix `ConsoleIO` line prompts | `stdin.readLineSync() ?? ''` makes EOF indistinguishable from a blank line. `ClixInput` trims it, uses a default when configured, or returns an empty string; a rejecting validator can keep retrying at EOF. `Confirm` uses its default, or returns false without one. Available piped lines can supply answers. |
| Mamba selector/picker and generated text prompt | A blank answer cancels with `null`; EOF through default Clix line I/O can therefore look like cancellation. A generated text prompt has no default/validator. |
| `mamba create` default setup I/O | Throws `MambaException` on a read that reaches EOF instead of silently accepting a default. Actual blank lines still select defaults: install yes, Git no, optional CLI-design skill no. Piped answers are supported. |
| Clix password/raw-key widgets | Do not assume line-prompt EOF or piping behavior applies; these can read bytes and modify real stdin modes. See the password limitations above. |

For `mamba create`, the unanswered steps are asked in install, Git, then optional
skill order. Each of `--install`, `--git`, and `--cli-maker` positively selects
its own action and skips only that confirmation. Supplying all three skips all
setup reads, even with closed stdin; supplying fewer means the remaining steps
still need answers. There are no negative versions of these setup flags.

A fake executor does not intercept command-owned terminal effects. Inject
application prompt services and explicit I/O in tests, and choose your own
noninteractive/EOF policy where deterministic automation requires it. Do not
rely on a TTY check alone to distinguish valid piped answers from missing input.

## Source-checked versions and pointers

These statements were checked against installed **Clix 1.2.0** and
**chalkdart 3.1.0** sources, resolved by `dart pub get --offline` and confirmed in
the resulting local `pubspec.lock`. The repository's `pubspec.yaml` specifies
compatible ranges (`^1.2.0` and `^3.1.0`), not permanently pinned widget behavior;
recheck after dependency upgrades. This is a source inspection, not a terminal
or assistive-technology certification.

Versioned package archives contain the dependency source paths below:

- [Clix 1.2.0 archive](https://pub.dev/api/archives/clix-1.2.0.tar.gz):
  `lib/src/core/io/console_io.dart`, `lib/src/core/style/color.dart`,
  `lib/src/core/style/style.dart`, `lib/src/core/style/theme.dart`;
  `lib/src/prompt/{prompt,input_prompt,confirm_prompt,password_prompt,select_prompt}.dart`;
  `lib/src/progress/spinner.dart`.
- [chalkdart 3.1.0 archive](https://pub.dev/api/archives/chalkdart-3.1.0.tar.gz):
  `lib/src/chalk.dart` (`ansiColorLevelForNewInstances`, `instance`, `level`,
  and the `level <= 0` rendering branch).
- Mamba: [`lib/mamba.dart`](https://github.com/louiss0/mamba/blob/main/lib/mamba.dart)
  (exports), [`lib/components.dart`](https://github.com/louiss0/mamba/blob/main/lib/components.dart)
  (adapters and `whileRunning`), and
  [`lib/mamba_cli.dart`](https://github.com/louiss0/mamba/blob/main/lib/mamba_cli.dart)
  (`_ClixConsoleIO`, setup prompts, and component templates).
- Existing behavioral coverage:
  [`test/components_test.dart`](https://github.com/louiss0/mamba/blob/main/test/components_test.dart)
  and [`test/clix_process_test.dart`](https://github.com/louiss0/mamba/blob/main/test/clix_process_test.dart).
  These are narrow automated checks, not evidence of password safety or
  concurrent-terminal ownership. The ticket 26 audit also records that its
  combined process-test run and documentation test/build did not complete; see
  the [verification record](https://github.com/louiss0/mamba/blob/main/docs/migration/26-terminal-verification.md) for
  those specific outcomes. A later full package test run passed, but that does
  not turn this source audit into terminal certification or expand the
  guarantees stated here.
