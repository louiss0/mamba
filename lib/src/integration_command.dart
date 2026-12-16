import 'dart:async';

import 'package:mamba/command.dart';
import 'package:mamba/registry.dart';

/// Internal command-like contract for executor-owned integration commands.
///
/// This is deliberately independent of [Command] so integrations cannot be
/// placed in application command arrays. The executor adapts instances into
/// root commands. It is exported only through `src` for framework libraries.
abstract base class IntegrationCommand {
  new({
    this.longDescription,
    this.aliases,
    this.mandatoryPositionals,
    this.discretionaryPositionals,
    this.variadic,
    this.flags,
    this.options,
  });

  /// Detailed help and manual-description prose.
  final String? longDescription;

  /// Additional command spellings.
  final List<Alias>? aliases;

  /// Required positionals.
  final List<MandatoryPositional<Object?>>? mandatoryPositionals;

  /// Optional or defaulted positionals.
  final List<DiscretionaryPositional<Object?>>? discretionaryPositionals;

  /// Validation for trailing arguments.
  final Variadic? variadic;

  /// Command-local flags.
  final List<Flag<Object?>>? flags;

  /// Command-local options.
  final List<Option<Object?>>? options;

  /// The registry snapshot assigned during executor construction.
  late RegistryRecord registryRecord;

  /// The command spelling.
  String get name;

  /// A brief help description.
  String get shortDescription;

  /// Runs the integration after parsing.
  FutureOr<String?> run(ValueOf valueOf, List<String> args);
}
