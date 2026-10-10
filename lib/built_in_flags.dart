import 'package:mamba/command.dart';

/// Reusable ordinary flag declarations supplied by Mamba.
/// Help and version are intrinsic parser controls, not declarations.
abstract final class MambaBuiltInFlags {
  static const dryRun = BooleanFlag(
    'dry-run',
    description: 'Show what would happen without changing anything.',
  );

  static const verbose = CountFlag(
    'verbose',
    short: 'V',
    description: 'Increase output verbosity.',
  );
}
