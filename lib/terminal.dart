import 'dart:convert';
import 'dart:io';

import 'package:trelis/trelis.dart';

import 'src/terminal_input.dart';

// Real piped or redirected SDK stdin is process-dependent. Child VMs in
// trelis_process_test.dart exercise this wiring; parent-VM coverage cannot
// portably measure it.
// coverage:ignore-start
final _sequentialStandardInput = SequentialInputStream(
  stdin.transform(utf8.decoder),
);
// coverage:ignore-end

/// Creates the default structural theme used by Mamba-generated components.
///
/// A real terminal uses Trelis's native console I/O. A piped or redirected
/// standard input instead uses a scripted recipe bound to that input, with
/// rich interaction disabled. The scripted input gives one line-sized answer
/// bundle to each prompt reader so sequential prompts each receive their own
/// piped answer instead of the first prompt consuming the complete pipe in one
/// read. Every default theme shares one process-wide sequential input adapter,
/// so independently constructed components can prompt one after another even
/// though process standard input is a single-subscription stream. Small unused
/// input continues flowing so end-of-input can complete the process stdin
/// subscription; at a bounded high-water mark the adapter pauses stdin until a
/// later prompt consumes enough input.
///
/// Applications that need custom colors, interaction preferences, output
/// routing, or a different structural layout can construct their own
/// [StructuralTheme] and pass it to a generated component or
/// `CreateProjectCommand`.
StructuralTheme mambaTerminalTheme() {
  if (stdin.hasTerminal) {
    // A test runner cannot give the parent VM terminal stdin.
    // coverage:ignore-start
    return RailTheme();
    // coverage:ignore-end
  }
  // The piped branch depends on the process's real stdin/stdout type, so
  // child-process tests measure its behavior rather than parent-VM coverage.
  // coverage:ignore-start
  return RailTheme(
    io: IoRecipe.scripted(
      input: _sequentialStandardInput,
      output: stdout,
      ownershipIdentity: stdout,
      supportsRich: false,
    ),
  );
  // coverage:ignore-end
}
