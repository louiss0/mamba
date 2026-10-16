import 'dart:convert';
import 'dart:io';

import 'package:dart_style/dart_style.dart';
import 'package:mamba/command.dart';
import 'package:mamba/errors.dart';
import 'package:mamba/src/scaffold_syntax.dart';
import 'package:path/path.dart' as p;
import 'package:pub_semver/pub_semver.dart';
import 'package:yaml/yaml.dart';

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

void _writeBytes(File file, List<int> bytes) {
  file.writeAsBytesSync(bytes);
}

/// The supported Dart declaration kinds and their exact CLI spellings.
enum const DeclarationKind(final String spelling, final String modifier)
    implements MambaEnumValue {
  plain('plain', 'class'),
  closed('final', 'final class'),
  contract('interface', 'interface class'),
  abstractClass('abstract', 'abstract class'),
  abstractContract('abstract-interface', 'abstract interface class'),
  base('base', 'base class'),
  sealed('sealed', 'sealed class');

  @override
  String get value => spelling;
}

/// Writes ordinary Dart declarations without starting a child process.
final class DeclarationScaffolder(
  final Directory root, {
  String Function(String source)? formatSource,
  void Function(File file, List<int> bytes)? writeFile,
}) {
  final void Function(File, List<int>) _write = writeFile ?? _writeBytes;
  final String Function(String) _format =
      formatSource ?? DartFormatter(languageVersion: Version(3, 13, 0)).format;

  String scaffold(
    String name, {
    DeclarationKind kind = DeclarationKind.closed,
    bool service = false,
    String? directory,
    String? targetPath,
    bool append = false,
    bool test = false,
  }) {
    if ((targetPath != null) != append) {
      throw MambaException(
        append
            ? '--append requires a file argument.'
            : 'The file argument requires --append.',
      );
    }
    if (append && directory != null) {
      throw MambaException('--directory cannot be combined with --append.');
    }
    final packageName = _readPackageName();
    final words = name.split('_');
    if (service) {
      while (words.isNotEmpty && words.last == 'service') {
        words.removeLast();
      }
      words.add('service');
    }
    final fileName = words.join('_');
    final destination = directory ?? (service ? 'lib/src/services' : 'lib/src');
    final file = File(
      p.normalize(
        p.absolute(
          root.path,
          targetPath ?? p.join(destination, '$fileName.dart'),
        ),
      ),
    );
    _validateDirectory(file.parent.path, service: service);
    if (!file.path.endsWith('.dart')) {
      throw MambaException('The destination must be a .dart file.');
    }
    if (append && !file.existsSync()) {
      throw MambaException('Cannot append $name: ${file.path} does not exist.');
    }
    if (!append &&
        FileSystemEntity.typeSync(file.path, followLinks: false) !=
            FileSystemEntityType.notFound) {
      throw MambaException('Cannot create $name: the file already exists.');
    }
    if (append) {
      _validateDirectory(p.dirname(_resolvedPath(file.path)), service: service);
    }
    final typeName = fileName
        .split('_')
        .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
        .join();
    final declaration =
        '${service ? 'interface class' : kind.modifier} const $typeName();\n';
    final proposed = append
        ? appendScaffoldDeclaration(
            file.readAsStringSync(),
            declaration,
            file.path,
          )
        : declaration;
    validateScaffoldSource(proposed, file.path, requireModernLanguage: true);
    final source = _format(proposed);
    validateScaffoldSource(source, file.path, requireModernLanguage: true);
    final outputs = <File, String>{file: source};
    if (test) {
      final libraryPath = p
          .relative(file.path, from: p.absolute(root.path, 'lib'))
          .replaceAll(p.separator, '/');
      final testFile = File(
        p.join(
          root.path,
          'test',
          '${p.withoutExtension(libraryPath)}_test.dart',
        ),
      );
      if (!append &&
          FileSystemEntity.typeSync(testFile.path, followLinks: false) !=
              FileSystemEntityType.notFound) {
        throw MambaException(
          'Cannot create $name: the test file already exists.',
        );
      }
      final resolvedTestRoot = p.join(
        _resolvedPath(p.absolute(root.path)),
        'test',
      );
      if (!p.isWithin(
        resolvedTestRoot,
        _resolvedPath(p.absolute(testFile.path)),
      )) {
        throw MambaException(
          'The test destination must stay inside the package test/ directory.',
        );
      }
      final existingTest = append && testFile.existsSync()
          ? testFile.readAsStringSync()
          : null;
      final sourceUri = 'package:$packageName/$libraryPath';
      final sourcePrefix = existingTest == null
          ? 'scaffold'
          : scaffoldTestSourcePrefix(
              existingTest,
              testFile.path,
              uri: sourceUri,
              names: {typeName},
            );
      final imports = [
        ScaffoldTestImport(sourceUri, {typeName}, prefix: sourcePrefix),
        ScaffoldTestImport('package:test/test.dart', {'group', 'test'}),
      ]..sort((a, b) => a.uri.compareTo(b.uri));
      final group =
          '  group($sourcePrefix.$typeName, () {\n'
          "    test('add behavior tests', () {},\n"
          "      skip: 'Replace this placeholder with behavior tests.');\n"
          '  });\n';
      final directives = imports
          .map(
            (request) =>
                scaffoldImportDirective(request.uri, prefix: request.prefix),
          )
          .join('\n');
      final proposedTest = existingTest != null
          ? appendScaffoldTestGroup(
              existingTest,
              group,
              testFile.path,
              imports: imports,
            )
          : '$directives\n\nvoid main() {\n$group}\n';
      validateScaffoldSource(
        proposedTest,
        testFile.path,
        requireModernLanguage: true,
      );
      final formattedTest = _format(proposedTest);
      validateScaffoldSource(
        formattedTest,
        testFile.path,
        requireModernLanguage: true,
      );
      outputs[testFile] = formattedTest;
    }
    _commit(outputs);
    return '${append ? 'Appended' : 'Created'} ${service ? 'service' : 'class'} in ${file.path}.';
  }

  void _commit(Map<File, String> outputs) {
    final originals = <File, List<int>?>{
      for (final file in outputs.keys)
        file: file.existsSync() ? file.readAsBytesSync() : null,
    };
    final touched = <File>[];
    try {
      for (final entry in outputs.entries) {
        entry.key.parent.createSync(recursive: true);
        touched.add(entry.key);
        _write(entry.key, utf8.encode(entry.value));
      }
    } on Object catch (error) {
      final rollbackErrors = <String>[];
      for (final file in touched.reversed) {
        try {
          final original = originals[file];
          if (original != null) {
            _write(file, original);
          } else if (file.existsSync()) {
            file.deleteSync();
          }
        } on Object catch (rollbackError) {
          rollbackErrors.add('$rollbackError');
        }
      }
      if (rollbackErrors.isNotEmpty) {
        throw MambaException(
          'Scaffolding failed: $error. Rollback also failed: ${rollbackErrors.join('; ')}',
        );
      }
      rethrow;
    }
  }

  void _validateDirectory(String directory, {required bool service}) {
    final packageRoot = p.normalize(p.absolute(root.path));
    void check(String target, String base, {bool resolveReserved = false}) {
      final lib = p.join(base, 'lib');
      final fixedServices = p.join(lib, 'src', 'services');
      final components = resolveReserved
          ? _resolvedPath(p.join(lib, 'components'))
          : p.join(lib, 'components');
      final services = resolveReserved
          ? _resolvedPath(fixedServices)
          : fixedServices;
      final valid = service
          ? p.equals(target, fixedServices)
          : p.isWithin(lib, target) &&
                !p.equals(target, components) &&
                !p.isWithin(components, target) &&
                !p.equals(target, services) &&
                !p.isWithin(services, target);
      if (!valid) {
        throw MambaException(
          'Invalid ${service ? 'service' : 'class'} directory: $directory.',
        );
      }
    }

    check(directory, packageRoot);
    check(
      _resolvedPath(directory),
      _resolvedPath(packageRoot),
      resolveReserved: true,
    );
  }

  String _resolvedPath(String path) {
    if (FileSystemEntity.typeSync(path, followLinks: false) !=
        FileSystemEntityType.notFound) {
      return File(path).resolveSymbolicLinksSync();
    }
    return p.join(_resolvedPath(p.dirname(path)), p.basename(path));
  }

  String _readPackageName() {
    final pubspec = File(p.join(root.path, 'pubspec.yaml'));
    if (!pubspec.existsSync()) {
      throw MambaException(
        'Run scaffolding from a Dart package root with pubspec.yaml.',
      );
    }
    try {
      final Object? document = loadYaml(pubspec.readAsStringSync());
      if (document
          case {
            'name': final String name,
            'environment': {'sdk': final String sdk},
          }
          when RegExp(r'^[a-zA-Z_][a-zA-Z0-9_]*$').hasMatch(name) &&
              !_reservedPackageNames.contains(name.toLowerCase())) {
        final constraint = VersionConstraint.parse(sdk);
        if (!constraint.isEmpty &&
            !constraint.allowsAny(VersionRange(max: Version(3, 13, 0)))) {
          return name;
        }
      }
    } on YamlException {
      throw MambaException('pubspec.yaml must be valid YAML.');
    } on FormatException {
      throw MambaException(
        'pubspec.yaml must declare a valid Dart SDK constraint.',
      );
    }
    throw MambaException(
      'pubspec.yaml must declare a valid package name and Dart 3.13+ SDK lower bound.',
    );
  }
}
