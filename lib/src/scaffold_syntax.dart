import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:mamba/errors.dart';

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
String scaffoldImportDirective(String uri) =>
    'import ${scaffoldStringLiteral(uri)};';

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

/// Inserts a test group into a conventional block-bodied top-level main.
///
/// [imports] contains library URIs, not import directives. Existing source is
/// retained verbatim outside the targeted insertions.
String appendScaffoldTestGroup(
  String source,
  String group,
  String path, {
  required List<String> imports,
}) {
  final unit = _parseAppendTarget(source, path);
  final mains = unit.declarations
      .whereType<FunctionDeclaration>()
      .where((declaration) => declaration.name.lexeme == 'main')
      .toList();
  if (mains.length != 1) {
    throw MambaException(
      'Cannot append to $path: expected one block-bodied test main().',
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
  final requiredImports = imports.toSet();
  for (final directive in existingImports) {
    final candidates = {
      directive.uri.stringValue,
      for (final configuration in directive.configurations)
        configuration.uri.stringValue,
    };
    if (candidates.any(requiredImports.contains) &&
        (directive.prefix != null ||
            directive.combinators.isNotEmpty ||
            directive.configurations.isNotEmpty ||
            directive.deferredKeyword != null)) {
      throw MambaException(
        'Cannot append to $path: required import ${directive.uri.stringValue} '
        'must be unconditional and unprefixed without show or hide.',
      );
    }
  }
  final missing = requiredImports.difference({
    for (final directive in existingImports) directive.uri.stringValue,
  }).toList()..sort();
  if (missing.isNotEmpty) {
    final directives = missing.map(scaffoldImportDirective).join('\n');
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
