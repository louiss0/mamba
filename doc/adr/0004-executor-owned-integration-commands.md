# Executor-owned integration commands

Supersedes the registration part of [ADR 0002](0002-optional-manual-command.md).

`CompletionCommand` and `ManualCommand` are executor-owned integration commands rather than ordinary application commands. They form an independent internal `IntegrationCommand` hierarchy and are supplied through the executor's nullable `completionCommand` and `manualCommand` properties. They are no longer subtypes of `Command`, so placing one in an application command array is a compile-time type error. Both inheritance branches use Dart `base` types, preventing external interface bridges between ordinary commands and integration commands.

When present, the executor privately adapts integrations into canonical root-level invocation commands. Application commands retain their configured order; `completion` is appended before `manual`. Registry records flatten the adapters invisibly as ordinary root command entries, so completion artifacts document manual generation and manual pages document completion generation. No integration spelling is reserved while the corresponding property is absent; natural duplicate validation applies only after insertion. Default command paths may select either integration.

The integration contract intentionally carries only basic command-like metadata, simple inputs, the executor-assigned registry record, and `run`. It excludes group behavior, structured input groups, rich manual metadata, and hooks. Input declarations remain constructor-fixed. Subclasses may customize command metadata and behavior and may choose different names, subject to ordinary collision validation. Reusing an integration object across executors shares its mutable registry-record state; the latest executor assignment wins.

This is a hard breaking major-version change. It preserves the opt-in nature of completion and manual generation while making their ownership, cardinality, placement, and ordering explicit.
