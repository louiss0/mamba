import 'package:mamba/command.dart';

/// Prepared flag declarations supplied by Mamba for applications to opt into.
///
/// Register these explicitly before reading them through [ValueOf]. They have
/// no automatic application effects. Unlike these prepared flags, built-in
/// help and version flags are recognized automatically as parser controls;
/// they are not declaration handles.
abstract final class MambaPreparedFlags {
  /// A false-by-default switch; application code decides what dry-run means.
  static const dryRun = BooleanFlag(
    'dry-run',
    description: 'Show what would happen without changing anything.',
  );

  /// A zero-by-default verbosity count with short spelling `-V`.
  static const verbose = CountFlag(
    'verbose',
    short: 'V',
    description: 'Increase output verbosity.',
  );
}
