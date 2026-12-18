# Prompt components

## Components created by Mamba

Mamba creates four kinds of reusable component under
`lib/components/<name>.dart`. Each is a plain class that owns one Trelis
interaction, not a registered command, an argv declaration, or a callable
function. Await its async `render()` method and handle its result in application
code; answers do not become `ValueOf` inputs. Scaffolding command recipes belong
in the application's `AGENTS.md`.

Every generated constructor accepts an optional `StructuralTheme` and stores it
as `theme`. Because the default theme is constructed when omitted, generated
constructors are not `const`. When omitted, the component uses
`mambaTerminalTheme()`:

- terminal standard input: Trelis native console I/O;
- piped or redirected standard input: scripted linear I/O bound to that input.

Inject a `StructuralTheme` in tests or when the application needs custom I/O,
interaction preferences, colors, or structural layout.

### Prompt

`Future<PromptResult<String>> render()` calls
`theme.textInput(label).prompt()` and returns the native Trelis outcome
unchanged. Read the string only from `Accepted<String>`. Blank input is not
translated into cancellation by Mamba; Trelis owns the text-input semantics.

The generated wrapper has no validator and no application-specific initial
value. Add these deliberately if the application needs them.

### Selector

The component is generic: its constructor requires `List<Choice<T>> choices` in
addition to the optional label and theme. `Future<PromptResult<T>> render()`
calls `theme.select<T>(label, choices).prompt()`.

`Choice(value, label)` pairs the typed value returned by Trelis with the label
shown to the reader. The result is the typed choice value inside `Accepted<T>`,
not a list index and not automatically a nullable value.

### Picker

`Future<PromptResult<String>> render()` calls
`theme.directoryPicker(label, base: base).prompt()`. The generated constructor
exposes optional `String? base`; omitting it lets Trelis choose its default
starting location.

The picker chooses directories, not files. An accepted value is a directory path
inside `Accepted<String>`; cancellation and EOF remain distinct outcomes.

### Indicator

`Future<T> render<T>(Future<T> Function() work)` starts
`theme.spinner(label)` and returns `spinner.run(work)`. Trelis finishes the
spinner according to the work outcome before returning or rethrowing. This is
scoped cleanup for work that settles, not a process-termination guarantee.

## Underlying toolkit and documentation

These components use **Trelis**, Mamba's prompting and progress toolkit. Read
the [Trelis API documentation](https://pub.dev/documentation/trelis/latest/trelis/)
for component contracts and the [Trelis package guide](https://pub.dev/packages/trelis)
for its broader feature set. Check the consuming application's resolved version
before adopting an upstream signature or behavior.

Mamba intentionally re-exports a curated Trelis API from
`package:mamba/mamba.dart`: structural themes, prompt/feedback handles, prompt
outcomes, `Choice`, `IoRecipe`, `OutputProfile`, interaction preferences,
feedback controls and outcomes, and core color customization types. Advanced or
specialized Trelis value models may require a direct `package:trelis/trelis.dart`
import. Trelis is a dependency implementation detail exposed for terminal
composition; it is not Mamba's argv parser or configuration loader.

## Prompt outcomes

Every interactive prompt returns `PromptResult<T>` with five cases:

| Outcome | Meaning |
| --- | --- |
| `Accepted<T>` | Validated answer; read `value`. |
| `Cancelled<T>` | The reader cancelled this prompt. |
| `Interrupted<T>` | The reader interrupted the prompt. |
| `InputEnded<T>` | Input reached EOF before acceptance. |
| `Unavailable<T>` | The prompt could not run; inspect `reason`. |

Do not collapse these outcomes unless the application deliberately chooses a
policy. In particular, do not recreate the pre-Trelis `null`-on-blank contract
in generated components.

## Additional prompt choices

Use the generated components when their contracts fit. For needs beyond those
wrappers, inspect the installed Trelis API before choosing another component.
Useful families include:

| Component | Purpose and result |
| --- | --- |
| `theme.textInput` | Text as `PromptResult<String>`, with initial value, requiredness, validation, and length controls. |
| `theme.confirm` / `checkbox` / `toggle` | Boolean answer as `PromptResult<bool>`. Prefer an explicit false initial value for destructive actions. |
| `theme.select` / `radio` / `searchSelect` | One typed choice as `PromptResult<T>`. |
| `theme.multiSelect` / `sortableSelect` | Typed choice lists as `PromptResult<List<T>>`. |
| `theme.password` | Secret text as `PromptResult<String>`; Mamba adds no secret-storage or redaction guarantee. |
| `theme.filePicker` / `directoryPicker` | Filesystem paths as `PromptResult<String>`. |
| `theme.numberInput`, date/time, network-shaped, key capture, and formatted input families | Specialized Trelis value types; inspect the resolved API before use. |

Direct Trelis handles use `.prompt()` with no runtime arguments. I/O,
interaction mode, color, output profile, and environment composition belong to
the theme, usually through its constructor or `IoRecipe`.

For progress beyond the generated indicator, Trelis exports text feedback,
progress, spinner, and multi-spinner handles. Inspect their control, finish,
and `run` contracts rather than assuming they share one lifecycle shape.

## Interaction and automation boundaries

Trelis automatic interaction uses rich presentation when supported and linear
presentation otherwise. Linear interaction is still interactive: it can use
commands such as `/cancel`, multi-stage review input, and EOF outcomes. Do not
describe it as noninteractive mode.

A direct default `RailTheme()` uses native Trelis I/O and reports `Unavailable`
when console input is not interactive. Prefer `mambaTerminalTheme()` or the
generated component default when piped answers must work. Mamba's adaptive
factory binds piped stdin to scripted linear input and gives one line-sized
answer bundle to each prompt reader so sequential prompts can each receive an
answer.

Prompting is application-owned behavior. Gate it explicitly for interactive
workflows, and keep scripts deterministic without prompts. A selected answer or
confirmation is not a substitute for argv validation or application business
rules. Keep prompt/progress output from contaminating machine-readable output.

`Executor.fake()` neither answers prompts nor suppresses progress or other
component effects; see the [executor ownership boundary](../SKILL.md#own-dependencies-and-shared-state)
and [Testing](testing.md). Tests must control the application's prompt boundary;
providing `standardInput` to a fake executor only supplies buffered input to a
command pre-hook, not answers to terminal prompts. Inject a `StructuralTheme`
created with `IoRecipe.scripted`, or inject a narrower application-owned prompt
service.

`mamba create` has stricter setup policy: only `Accepted<bool>` supplies an
install/Git answer, while cancellation, interruption, EOF, and unavailability
abort with `MambaException`. Do not generalize that policy to arbitrary
application prompts; those applications own their outcome handling.
