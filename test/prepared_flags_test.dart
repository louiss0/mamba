import 'package:mamba/command.dart';
import 'package:mamba/errors.dart';
import 'package:mamba/parser.dart';
import 'package:mamba/prepared_flags.dart';
import 'package:mamba/registry.dart';
import 'package:test/test.dart';

void main() {
  group('Prepared flags', () {
    test('dry-run and verbosity remain opt-in typed declarations', () {
      final parser = Parser(
        CommandRegistry.create(
          'tool',
          'Tool.',
          flags: [MambaPreparedFlags.dryRun, MambaPreparedFlags.verbose],
        ),
      );
      final omitted = parser.parse([]).$2;
      expect(omitted(MambaPreparedFlags.dryRun), isFalse);
      expect(omitted(MambaPreparedFlags.verbose), 0);
      final supplied = parser.parse(['--dry-run', '-VV']).$2;
      expect(supplied(MambaPreparedFlags.dryRun), isTrue);
      expect(supplied(MambaPreparedFlags.verbose), 2);
    });
  });
  group('Prepared options', () {
    test('prepared URLs pass through optional scheme restrictions', () {
      final url = MambaPreparedOptions.url(allowedSchemes: ['HTTPS']);
      final parser = Parser(
        CommandRegistry.create('app', 'App.', options: [url]),
      );
      expect(
        parser.parse(['-u=https://localhost']).$2(url)?.original,
        'https://localhost',
      );
      expect(
        () => parser.parse(['-u=ftp://localhost']),
        throwsA(isA<MambaParseException>()),
      );
      expect(
        () => CommandRegistry.create(
          'app',
          'App.',
          options: [MambaPreparedOptions.url(allowedSchemes: [])],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });
    test(
      'prepared files restrict explicit suffixes and allow unconstrained names',
      () {
        final restricted = MambaPreparedOptions.file(suffixes: ['.txt']);
        final parser = Parser(
          CommandRegistry.create('app', 'App.', options: [restricted]),
        );
        expect(parser.parse(['-f=README.txt']).$2(restricted), 'README.txt');
        expect(
          () => parser.parse(['-f=README.TXT']),
          throwsA(isA<MambaParseException>()),
        );
        final any = MambaPreparedOptions.file();
        expect(
          Parser(CommandRegistry.create('app', 'App.', options: [any]))
              .parse(['-f=README'])
              .$2(any),
          'README',
        );
      },
    );
    test('file suffixes require leading dots at registration', () {
      final file = MambaPreparedOptions.file(suffixes: ['txt']);
      expect(
        () => CommandRegistry.create('tool', 'Tool.', options: [file]),
        throwsA(isA<MambaRegistryError>()),
      );
    });
    test(
      'file uses lowercase f and folder uses uppercase F without collisions',
      () {
        final file = MambaPreparedOptions.file(suffixes: ['.txt']);
        final folder = MambaPreparedOptions.folder();
        final url = MambaPreparedOptions.url();
        final parser = Parser(
          CommandRegistry.create('tool', 'Tool.', options: [file, folder, url]),
        );
        final omitted = parser.parse([]).$2;
        expect(omitted(file), isNull);
        expect(omitted(folder), isNull);
        expect(omitted(url), isNull);
        final valueOf = parser.parse([
          '-f',
          'input.txt',
          '-F',
          'output/',
          '-u',
          'https://example.com',
        ]).$2;
        final String? fileValue = valueOf(file);
        final String? folderValue = valueOf(folder);
        final UrlValue? urlValue = valueOf(url);
        expect(fileValue, 'input.txt');
        expect(folderValue, 'output/');
        expect(urlValue?.original, 'https://example.com');
        expect(file.suffixes, ['.txt']);
      },
    );
    test(
      'factories produce fresh declarations retaining their suffix lists',
      () {
        final suffixes = ['.txt'];
        final file = MambaPreparedOptions.file(suffixes: suffixes);
        expect(identical(file.suffixes, suffixes), isTrue);
        expect(file.suffixes, ['.txt']);
        expect(identical(file, MambaPreparedOptions.file()), isFalse);
      },
    );
  });
}
