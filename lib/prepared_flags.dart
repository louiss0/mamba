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

/// Conventional named options, with no automatic application effects.
///
/// Retain the result of each factory and register it before reading [ValueOf].
/// Each call creates a new declaration identity. Use the ordinary option
/// factories for required, defaulted, or repeated declarations.
abstract final class MambaPreparedOptions {
  /// Declares `--file` / `-f`, with optional literal file suffix restrictions and Carapace filters.
  /// Each suffix requires a leading dot, such as `.txt`, validated at registration.
  static FilePathOption file({List<String> suffixes = const []}) =>
      FilePathOption(
        'file',
        short: 'f',
        description: 'Input file path.',
        suffixes: suffixes,
      );

  /// Declares `--folder` / `-F`, retaining the trailing separator.
  static FolderPathOption folder() =>
      FolderPathOption('folder', short: 'F', description: 'Input folder path.');

  /// Declares `--url` / `-u`, returning a validated [UrlValue].
  static UrlOption url({List<String>? allowedSchemes}) => UrlOption(
    'url',
    short: 'u',
    description: 'Input hosted URL.',
    allowedSchemes: allowedSchemes,
  );
}
