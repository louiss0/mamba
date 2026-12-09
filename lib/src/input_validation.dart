// Pub excludes these package names, including contextual keywords, while
// retaining historical exceptions such as async, base, and dynamic.
// Source: https://github.com/dart-lang/pub/blob/master/lib/src/utils.dart
const _reservedPackageNames = {
  'abstract',
  'as',
  'assert',
  'await',
  'break',
  'case',
  'catch',
  'class',
  'const',
  'continue',
  'covariant',
  'default',
  'deferred',
  'do',
  'else',
  'enum',
  'export',
  'extends',
  'external',
  'false',
  'final',
  'finally',
  'for',
  'hide',
  'if',
  'implements',
  'import',
  'in',
  'inline',
  'interface',
  'is',
  'late',
  'library',
  'mixin',
  'new',
  'null',
  'of',
  'on',
  'operator',
  'part',
  'required',
  'rethrow',
  'return',
  'sealed',
  'set',
  'super',
  'switch',
  'this',
  'throw',
  'true',
  'try',
  'type',
  'var',
  'void',
  'while',
  'with',
  'yield',
};

final _pubPackageNamePattern = RegExp(r'[a-zA-Z_][a-zA-Z0-9_]*');

/// Whether [name] is a package identifier Pub accepts.
bool isValidPubPackageName(String name) =>
    matchesEntireValue(_pubPackageNamePattern, name) &&
    !_reservedPackageNames.contains(name.toLowerCase());

/// Shared rules for checking declared defaults and explicitly parsed values.
bool matchesEntireValue(RegExp regex, String value) {
  // Let alternatives and lazy quantifiers backtrack against an absolute end
  // assertion. `$` would also accept a line ending when multiline is enabled.
  final whole = RegExp(
    '(?:${regex.pattern})(?![\\s\\S])',
    caseSensitive: regex.isCaseSensitive,
    multiLine: regex.isMultiLine,
    dotAll: regex.isDotAll,
    unicode: regex.isUnicode,
  );
  return whole.matchAsPrefix(value) != null;
}

final _fileSuffix = RegExp(r'\.[A-Za-z0-9._+-]+');

/// File suffixes require a leading dot and a nonempty, literal suffix.
bool isValidFileSuffix(String suffix) =>
    matchesEntireValue(_fileSuffix, suffix);

/// The lexical file check runs separately; suffix matching never routes tokens.
bool acceptsFileSuffix(List<String> suffixes, String value) =>
    suffixes.isEmpty || suffixes.any(value.endsWith);

final _urlScheme = RegExp(r'[A-Za-z][A-Za-z0-9+.-]*');

/// An allowlist contains bare RFC scheme names, never full URLs.
bool isValidUrlScheme(String scheme) => matchesEntireValue(_urlScheme, scheme);

/// Scheme names, not full URLs. Matching is ASCII case-insensitive.
bool acceptsUrlScheme(List<String>? allowedSchemes, String scheme) =>
    allowedSchemes == null ||
    allowedSchemes.any(
      (allowed) => allowed.toLowerCase() == scheme.toLowerCase(),
    );

bool followsNumericStep(num value, num origin, num step) {
  final increments = (value.toDouble() - origin.toDouble()) / step;
  return increments.isFinite &&
      (increments - increments.round()).abs() <= 1e-12;
}
