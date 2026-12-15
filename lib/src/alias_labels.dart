import 'package:mamba/command.dart';

/// Formats command aliases as a comma-separated display list.
String formatAliases(List<Alias>? aliases) => [
  for (final alias in aliases ?? const <Alias>[])
    '${alias.name}${alias.deprecated ? ' (deprecated)' : ''}',
].join(', ');
