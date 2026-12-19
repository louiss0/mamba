/// A PascalCase type name derived from an underscore-separated scaffold name.
String scaffoldPascalCase(String name) => name
    .split('_')
    .where((word) => word.isNotEmpty)
    .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
    .join();

/// URI-encodes each slash-separated package library path segment.
String scaffoldPackageUriPath(String libraryPath) =>
    Uri(pathSegments: libraryPath.split('/')).path;

/// A Dart string literal that preserves interpolation and quote characters.
String scaffoldStringLiteral(String value) {
  final replacements = <String, String>{
    r'\': r'\\',
    "'": r"\'",
    r'$': r'\$',
    '\r': r'\r',
    '\n': r'\n',
  };
  final escaped = replacements.entries.fold(
    value,
    (source, replacement) =>
        source.replaceAll(replacement.key, replacement.value),
  );
  return "'$escaped'";
}

/// Renders a required import without interpreting path text as Dart source.
String scaffoldImportDirective(String uri, {String? prefix}) =>
    'import ${scaffoldStringLiteral(uri)}${prefix == null ? '' : ' as $prefix'};';
