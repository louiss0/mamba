import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:mamba/errors.dart';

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

/// Checks syntax only; imports and types are deliberately not resolved.
void validateScaffoldSource(
  String source,
  String path, {
  bool requireModernLanguage = false,
}) {
  final unit = _parse(source, path);
  final override = unit.languageVersionToken;
  if (requireModernLanguage &&
      override != null &&
      (override.major < 3 || (override.major == 3 && override.minor < 13))) {
    throw MambaException(
      'Cannot scaffold $path: the file must use Dart 3.13 or newer.',
    );
  }
}

CompilationUnit _parse(String source, String path) {
  final result = parseString(
    content: source,
    path: path,
    throwIfDiagnostics: false,
  );
  if (result.errors.isNotEmpty) {
    final error = result.errors.first;
    final location = result.lineInfo.getLocation(error.offset);
    throw MambaException(
      'Cannot scaffold $path: invalid Dart syntax at '
      '${location.lineNumber}:${location.columnNumber}: ${error.message}',
    );
  }
  return result.unit;
}

CompilationUnit _parseAppendTarget(String source, String path) {
  final unit = _parse(source, path);
  if (unit.directives.any(
    (directive) => directive is PartDirective || directive is PartOfDirective,
  )) {
    throw MambaException(
      'Cannot append to $path: part and part of layouts are unsupported.',
    );
  }
  return unit;
}

/// Appends a declaration only after checking the existing and proposed source.
String appendScaffoldDeclaration(
  String source,
  String declaration,
  String path,
) {
  final unit = _parseAppendTarget(source, path);
  final proposed = _parseAppendTarget(declaration, path);
  final names = _declarationNames(unit).toSet();
  for (final name in _declarationNames(proposed)) {
    if (!names.add(name)) {
      throw MambaException(
        'Cannot append to $path: top-level name $name already exists.',
      );
    }
  }
  final combined = '$source\n$declaration';
  validateScaffoldSource(combined, path);
  return combined;
}

Iterable<String> _declarationNames(CompilationUnit unit) sync* {
  for (final member in unit.declarations) {
    switch (member) {
      case ClassDeclaration():
        yield member.namePart.typeName.lexeme;
      case EnumDeclaration():
        yield member.namePart.typeName.lexeme;
      case ExtensionTypeDeclaration():
        yield member.namePart.typeName.lexeme;
      case MixinDeclaration():
        yield member.name.lexeme;
      case TypeAlias():
        yield member.name.lexeme;
      case FunctionDeclaration():
        yield member.name.lexeme;
      case ExtensionDeclaration():
        if (member.name case final name?) yield name.lexeme;
      case TopLevelVariableDeclaration():
        for (final variable in member.variables.variables) {
          yield variable.name.lexeme;
        }
    }
  }
}

/// The names a generated group needs from one import, optionally qualified.
final class ScaffoldTestImport(
  final String uri,
  final Set<String> names, {
  final String? prefix,
});

/// Chooses a source qualifier without resolving the imported library.
///
/// Reuse a unique, unconditional prefix exposing the requested names when safe.
/// Otherwise add a fresh namespace, retaining existing imports and references.
/// Inspect tokens conservatively for shadowing; this does not resolve types.
String scaffoldTestSourcePrefix(
  String source,
  String path, {
  required String uri,
  required Set<String> names,
}) {
  final unit = _parseAppendTarget(source, path);
  final existing = unit.directives.whereType<ImportDirective>().toList();
  final matches = existing
      .where((directive) => _importsUri(directive, uri))
      .toList();
  for (final directive in matches) {
    final prefix = directive.prefix?.name;
    if (prefix != null &&
        !const {'group', 'test'}.contains(prefix) &&
        _compatibleImport(
          directive,
          ScaffoldTestImport(uri, names, prefix: prefix),
        ) &&
        existing.where((other) => other.prefix?.name == prefix).length == 1 &&
        _safeExistingPrefix(unit, directive, prefix)) {
      return prefix;
    }
  }
  final occupied = <String>{};
  for (var token = unit.beginToken; !token.isEof; token = token.next!) {
    occupied.add(token.lexeme);
  }
  var prefix = 'scaffold';
  var suffix = 2;
  while (occupied.contains(prefix)) {
    prefix = 'scaffold${suffix++}';
  }
  return prefix;
}

bool _safeExistingPrefix(
  CompilationUnit unit,
  ImportDirective directive,
  String prefix,
) {
  final prefixOffset = directive.prefix?.offset;
  for (var token = unit.beginToken; !token.isEof; token = token.next!) {
    if (token.lexeme == prefix &&
        token.offset != prefixOffset &&
        token.next?.lexeme != '.') {
      return false;
    }
  }
  return true;
}

bool _importsUri(ImportDirective directive, String uri) =>
    directive.uri.stringValue == uri ||
    directive.configurations.any(
      (configuration) => configuration.uri.stringValue == uri,
    );

bool _compatibleImport(ImportDirective directive, ScaffoldTestImport request) {
  if (directive.uri.stringValue != request.uri ||
      directive.prefix?.name != request.prefix ||
      directive.configurations.isNotEmpty ||
      directive.deferredKeyword != null) {
    return false;
  }
  for (final combinator in directive.combinators) {
    switch (combinator) {
      case ShowCombinator():
        final shown = combinator.shownNames.map((name) => name.name).toSet();
        if (!shown.containsAll(request.names)) return false;
      case HideCombinator():
        if (combinator.hiddenNames.any(
          (name) => request.names.contains(name.name),
        )) {
          return false;
        }
    }
  }
  return true;
}

/// Inserts a test group into a conventional block-bodied top-level main.
///
/// [imports] describes exactly the names used by the generated group. Existing
/// source is retained verbatim outside the targeted insertions.
String appendScaffoldTestGroup(
  String source,
  String group,
  String path, {
  required List<ScaffoldTestImport> imports,
}) {
  final unit = _parseAppendTarget(source, path);
  final mains = unit.declarations
      .whereType<FunctionDeclaration>()
      .where((declaration) => declaration.name.lexeme == 'main')
      .toList();
  if (mains.length != 1) {
    throw MambaException(
      'Cannot append to $path: not a test suite; expected one block-bodied test main().',
    );
  }
  final main = mains.single;
  final body = main.functionExpression.body;
  if (main.isGetter ||
      main.isSetter ||
      body is! BlockFunctionBody ||
      body.isGenerator) {
    throw MambaException(
      'Cannot append to $path: expected a block-bodied test main().',
    );
  }
  final insertion = body.block.rightBracket.offset;
  var combined =
      '${source.substring(0, insertion)}\n$group${source.substring(insertion)}';
  final existingImports = unit.directives.whereType<ImportDirective>().toList();
  final missing = <ScaffoldTestImport>[];
  for (final request in imports) {
    if (request.prefix == null &&
        existingImports.any(
          (directive) => request.names.contains(directive.prefix?.name),
        )) {
      throw MambaException(
        'Cannot append to $path: required import ${request.uri} conflicts with '
        'an existing import prefix for ${request.names.join(', ')}.',
      );
    }
    final matches = existingImports.where(
      (directive) =>
          _importsUri(directive, request.uri) &&
          directive.prefix?.name == request.prefix,
    );
    final sameUri = existingImports.any(
      (directive) => _importsUri(directive, request.uri),
    );
    if (request.prefix == null && matches.isEmpty && sameUri) {
      throw MambaException(
        'Cannot append to $path: required import ${request.uri} must be '
        'unconditional, unprefixed, and expose ${request.names.join(', ')}.',
      );
    }
    if (matches.isEmpty) {
      missing.add(request);
    } else if (matches.any(
      (directive) => !_compatibleImport(directive, request),
    )) {
      throw MambaException(
        'Cannot append to $path: required import ${request.uri} must be '
        'unconditional, ${request.prefix == null ? 'unprefixed' : 'prefixed as ${request.prefix}'}, '
        'and expose ${request.names.join(', ')}.',
      );
    }
  }
  missing.sort((a, b) => a.uri.compareTo(b.uri));
  if (missing.isNotEmpty) {
    final directives = missing
        .map(
          (request) =>
              scaffoldImportDirective(request.uri, prefix: request.prefix),
        )
        .join('\n');
    // Insert before existing imports so their trailing comments stay attached.
    // With no imports, follow a library directive (and its language marker).
    final library = unit.directives.whereType<LibraryDirective>().firstOrNull;
    final offset = existingImports.isNotEmpty
        ? existingImports.first.offset
        : library != null
        ? library.end
        : unit.declarations.first.offset;
    final prefix = library != null && existingImports.isEmpty ? '\n\n' : '';
    combined =
        '${combined.substring(0, offset)}$prefix$directives\n${combined.substring(offset)}';
  }
  validateScaffoldSource(combined, path);
  return combined;
}
