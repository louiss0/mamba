---
title: Bounded buffered standard input
description: Configure stdin buffering for commands with processed input
---

Mamba reads ordinary noninteractive standard input to EOF for selected commands
that use `HookRunner.preRun`. Interactive terminal stdin is ignored rather than
prompting automatically. Absence supplies `null`; an empty redirected stream is
present input containing zero bytes. Reading happens after persistent setup and
before the selected command's `preRun`; commands that do not use this processed
input boundary do not cause stdin to be read.

The default cap is 32 MiB (33,554,432 bytes). Configure it on `Executor`:

```dart
final bounded = Executor(
  'tool', 'Process data.', '1.0.0', [ImportCommand()],
  standardInputLimitBytes: 64 * 1024 * 1024,
);

final unlimited = Executor(
  'tool', 'Process data.', '1.0.0', [ImportCommand()],
  standardInputLimitBytes: null,
);
```

The value must be positive or `null`; zero and negative values are rejected
when the executor is configured. The same limit applies to fake input supplied
to `Executor.fake(standardInput: ...)`:

```dart
final input = ProcessedStandardInput(utf8.encode('payload'));
final result = await bounded.fake(standardInput: input).execute(['import']);
```

Overflow is an ordinary `preRun` failure. Mamba does not silently truncate;
the selected command's pre-run hook, `run`, and later post-hooks do not execute.
The read stops once overflow is known. Buffering is not streaming or
backpressure: a producer that stays under the cap but never closes can still
keep the invocation from reaching `preRun`. Setting the limit to unlimited
removes the byte bound and therefore requires the application to trust its
input source and manage memory risk.

Migration checklist:

1. Use the processed-input hook only where the command actually needs the
   complete input; it buffers the whole stream.
2. Assess expected input size and retain the safe default or set a suitable
   positive `standardInputLimitBytes` value.
3. Use `null` only when unlimited buffering is an intentional policy.
4. Handle overflow as a pre-run failure; do not assume truncated input is
   delivered. For fake tests, configure and supply input through the same API.

See the [executor reference](../reference/executor/) and
[hook lifecycle reference](../reference/hooks/) for boundary and phase details.
