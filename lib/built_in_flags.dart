import 'package:mamba/command.dart';

/// Reusable ordinary flag declarations supplied by Mamba.
///
/// Register these explicitly before reading them through [ValueOf]. They have
/// no automatic application effects. Help and version are intrinsic parser
/// controls, not declarations.
abstract final class MambaBuiltInFlags {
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
