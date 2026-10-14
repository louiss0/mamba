import 'package:mamba/mamba.dart';
import 'package:mamba/parser.dart';
import 'package:mamba/errors.dart';
import 'package:mamba/registry.dart';
import 'package:test/test.dart';

import 'path_url_fixtures.dart';

Parser _parser(List<Option<Object?>> options) =>
    Parser(CommandRegistry.create('tool', 'Test tool.', options: options));

void main() {
  for (final entry in pathForms.entries) {
    test('path structure through scalar and repeated forms: ${entry.key}', () {
      final path = PathOption('path');
      final paths = RepeatablePathOption('paths');
      final requiredPath = PathOption.required('source');
      final requiredPaths = RepeatablePathOption.required('sources');
      final defaultPath = PathOption.withDefault(
        'output',
        defaultValue: entry.value,
      );
      final defaultPaths = RepeatablePathOption.withDefault(
        'outputs',
        defaultValue: [entry.value],
      );
      final values =
          _parser([
            path,
            paths,
            requiredPath,
            requiredPaths,
            defaultPath,
            defaultPaths,
          ]).parse([
            '--path=${entry.value}',
            '--paths=${entry.value}',
            '--source=${entry.value}',
            '--sources=${entry.value}',
          ]).$2;
      expect(values(path), entry.value);
      expect(values(paths), [entry.value]);
      expect(values(requiredPath), entry.value);
      expect(values(requiredPaths), [entry.value]);
      expect(values(defaultPath), entry.value);
      expect(values(defaultPaths), [entry.value]);
    });
  }
  for (final entry in urlForms.entries) {
    test('URL structure through scalar and repeated forms: ${entry.key}', () {
      final url = UrlOption('url');
      final urls = RepeatableUrlOption('urls');
      final requiredUrl = UrlOption.required('endpoint');
      final requiredUrls = RepeatableUrlOption.required('endpoints');
      final value = UrlValue.parse(entry.value);
      final defaultUrl = UrlOption.withDefault('remote', defaultValue: value);
      final defaultUrls = RepeatableUrlOption.withDefault(
        'remotes',
        defaultValue: [value],
      );
      final values =
          _parser([
            url,
            urls,
            requiredUrl,
            requiredUrls,
            defaultUrl,
            defaultUrls,
          ]).parse([
            '--url=${entry.value}',
            '--urls=${entry.value}',
            '--endpoint=${entry.value}',
            '--endpoints=${entry.value}',
          ]).$2;
      expect(values(url)?.original, entry.value);
      expect(values(urls)?.single.original, entry.value);
      expect(values(requiredUrl).original, entry.value);
      expect(values(requiredUrls).single.original, entry.value);
      expect(values(defaultUrl).original, entry.value);
      expect(values(defaultUrls).single.original, entry.value);
    });
  }
  test('unique repeated options reject duplicates without echoing values', () {
    final paths = RepeatablePathOption('path', unique: true);
    final urls = RepeatableUrlOption('url', unique: true);
    final parser = _parser([paths, urls]);
    for (final args in [
      ['--path=./one', '--path=./one'],
      [
        '--url=https://example.com/?token=private',
        '--url=https://example.com/?token=private',
      ],
    ]) {
      expect(
        () => parser.parse(args),
        throwsA(
          isA<MambaParseException>().having(
            (error) => error.message,
            'safe message',
            isNot(contains('private')),
          ),
        ),
      );
    }
    final values = parser.parse([
      '--url=https://EXAMPLE.com',
      '--url=https://example.com',
      '--path=./one',
      '--path=one',
    ]).$2;
    expect(values(paths), ['./one', 'one']);
    expect(values(urls), hasLength(2));
  });

  test('registry rejects invalid paths and duplicate unique defaults', () {
    final duplicate = UrlValue.parse('https://example.com');
    for (final option in <Option<Object?>>[
      PathOption.withDefault('path', defaultValue: ''),
      PathOption.withDefault('path', defaultValue: r'C:\NUL.txt'),
      RepeatablePathOption.withDefault('paths', defaultValue: ['./ok', '']),
      RepeatablePathOption.withDefault(
        'paths',
        unique: true,
        defaultValue: ['./same', './same'],
      ),
      RepeatableUrlOption.withDefault(
        'urls',
        unique: true,
        defaultValue: [duplicate, UrlValue.parse(duplicate.original)],
      ),
    ]) {
      expect(() => _parser([option]), throwsA(isA<MambaRegistryError>()));
    }
  });
  test(
    'scalar and repeated declarations retain typed omission and default rules',
    () {
      final path = PathOption('path');
      final url = UrlOption('url');
      final requiredPath = PathOption.required('source');
      final requiredUrl = UrlOption.required('endpoint');
      final fallbackPath = PathOption.withDefault(
        'output',
        defaultValue: './out',
      );
      final fallbackUrl = UrlOption.withDefault(
        'remote',
        defaultValue: UrlValue.parse('https://example.com/default'),
      );
      final paths = RepeatablePathOption('include');
      final urls = RepeatableUrlOption('mirror');
      final requiredPaths = RepeatablePathOption.required('sources');
      final requiredUrls = RepeatableUrlOption.required('endpoints');
      final defaultPaths = RepeatablePathOption.withDefault(
        'outputs',
        defaultValue: ['./fallback'],
      );
      final defaultUrls = RepeatableUrlOption.withDefault(
        'remotes',
        defaultValue: [UrlValue.parse('https://example.com/fallback')],
      );
      final parser = _parser([
        path,
        url,
        requiredPath,
        requiredUrl,
        fallbackPath,
        fallbackUrl,
        paths,
        urls,
        requiredPaths,
        requiredUrls,
        defaultPaths,
        defaultUrls,
      ]);
      final args = [
        '--source=./in',
        '--endpoint=https://example.com',
        '--sources=./one',
        '--endpoints=https://example.com/one',
      ];
      final valueOf = parser.parse(args).$2;
      final String? absentPath = valueOf(path);
      final UrlValue? absentUrl = valueOf(url);
      final String source = valueOf(requiredPath);
      final UrlValue endpoint = valueOf(requiredUrl);
      final List<String>? absentPaths = valueOf(paths);
      final List<UrlValue>? absentUrls = valueOf(urls);
      final List<String> sources = valueOf(requiredPaths);
      final List<UrlValue> endpoints = valueOf(requiredUrls);
      expect([
        absentPath,
        absentUrl,
        absentPaths,
        absentUrls,
      ], everyElement(isNull));
      expect(source, './in');
      expect(endpoint.original, 'https://example.com');
      expect(valueOf(fallbackPath), './out');
      expect(valueOf(fallbackUrl).original, 'https://example.com/default');
      expect(sources, ['./one']);
      expect(endpoints.single.original, 'https://example.com/one');
      expect(valueOf(defaultPaths), ['./fallback']);
      expect(
        valueOf(defaultUrls).single.original,
        'https://example.com/fallback',
      );
      final explicit = parser.parse([
        ...args,
        '--outputs=./a',
        '--outputs=./b',
        '--remotes=https://example.com/a',
        '--remotes=https://example.com/b',
      ]).$2;
      expect(explicit(defaultPaths), ['./a', './b']);
      expect(explicit(defaultUrls).map((value) => value.original), [
        'https://example.com/a',
        'https://example.com/b',
      ]);
      expect(() => explicit(defaultPaths).add('./c'), throwsUnsupportedError);
      expect(() => explicit(defaultUrls).clear(), throwsUnsupportedError);
    },
  );
  test('path option rejects malformed paths in the inferred dialect', () {
    final path = PathOption('file');
    final parser = _parser([path]);
    for (final text in [
      '',
      '\u0000',
      '/tmp/a\u0000b',
      r'C:\bad<name.txt',
      r'C:\NUL.txt',
      r'C:\COM¹.txt',
      'C:\\trailing.',
      'C:\\trailing ',
      r'C:\bad:name',
      r'C:\bad?name',
      r'C:\bad"name',
      'C:\\bad\nname',
      r'\\server',
      r'\\server\',
      r'\\\share\file',
      r'\\?\relative\file',
      r'\\?\C:/file',
      r'\\.\PhysicalDrive0',
      r'\\?\GLOBALROOT\Device\file',
      r'folder\bad:name',
    ]) {
      expect(
        () => parser.parse(['--file=$text']),
        throwsA(isA<MambaParseException>()),
        reason: text,
      );
    }
  });
  test(
    'path option preserves Windows path text through its retained handle',
    () {
      final path = PathOption('file', short: 'f');
      final valueOf = _parser([path])
          .parse(['--file', r'C:\Users\Ada\My Documents\report.txt'])
          .$2;
      final String? result = valueOf(path);
      expect(result, r'C:\Users\Ada\My Documents\report.txt');
    },
  );
}
