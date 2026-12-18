# Trelis terminal prompting

Mamba uses Trelis as its terminal prompting toolkit. Clix is removed as a hard
breaking change: there are no compatibility aliases for the old dependency,
adapter types, re-exports, fixtures, or generated component contracts. This is
Mamba 2 migration work rather than a patch-level implementation substitution.

Trelis components are composed through structural themes. Generated Mamba
components therefore accept an optional `StructuralTheme` and return native
`PromptResult<T>` outcomes unchanged. Mamba does not recreate the old
`null`-on-blank cancellation adapter contract. Accepted, cancelled,
interrupted, input-ended, and unavailable outcomes are distinct application
decisions. Generated selectors are generic over `List<Choice<T>>`, generated
pickers expose `String? base`, and generated indicators use the Trelis spinner
`run` lifecycle.

`package:mamba/mamba.dart` exposes a curated Trelis surface rather than every
specialized upstream value model: structural themes, prompt and feedback
handles, prompt outcomes, `Choice`, `IoRecipe`, `OutputProfile`, interaction
preferences, feedback controls and outcomes, and usable color customization.
Advanced Trelis component value types remain available through a direct Trelis
import. The package depends on `trelis: ^1.0.0`; the stable major API boundary
is intentional, but dependency behavior must be rechecked after upgrades.

Project creation keeps its install and Git prompt injection seams, but the
default confirmations are private Trelis implementation details of
`CreateProjectCommand`. Only `Accepted<bool>` supplies an answer; cancellation,
interruption, input end, and unavailability abort with `MambaException`. Bare
Enter keeps the existing defaults: install yes and Git no.

Trelis native I/O does not treat piped stdin as console input; it reports
`Unavailable` there. Losing Mamba's piped-answer automation would be a silent
behavior regression, so `mambaTerminalTheme()` is the public adaptive factory.
It selects native Trelis I/O when stdin is a terminal and scripted linear I/O
bound to piped stdin otherwise. The scripted input gives one line-sized answer
bundle to each prompt reader so sequential prompts do not have the first prompt
consume the whole pipe in one operating-system read. All default themes share
one process-wide adapter because standard input is single-subscription; separate
per-theme adapters would prevent independently constructed components from
prompting one after another. Generated components and default project creation
use this factory unless a theme is injected.

The adapter cannot both preserve unlimited unread input for possible future
prompts and guarantee process exit while a pipe remains open: process stdin is
push-based and a live Dart subscription keeps the event loop occupied. It
therefore keeps small amounts of input flowing so EOF completes the underlying
subscription, but applies backpressure once 65,536 UTF-16 code units remain
buffered with no prompt listener. Large legitimate answer streams can continue
when later prompts drain the buffer; large trailing input that no prompt
consumes may keep the process attached to stdin. This trade-off is preferred to
unbounded memory growth or silently discarding answers.

Windows native console acquisition, restoration, and capability behavior belong
to Trelis. Mamba relies on Trelis's upstream Windows probes for that layer and
does not add a second native-console implementation. Mamba's own acceptance
evidence is narrower but mandatory: `dart run tool/verify.dart`, process-level
piped/closed-input tests, generated-component compilation and behavior tests,
public export tests, examples, fixtures, and coverage. Windows CI runs the
process-level Trelis and generated-code tests; this is not an interactive
terminal or accessibility certification.
