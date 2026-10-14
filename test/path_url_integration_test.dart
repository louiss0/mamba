import 'dart:math';

import 'package:mamba/mamba.dart';
import 'package:mamba/errors.dart';
import 'package:mamba/integrations.dart';
import 'package:mamba/parser.dart';
import 'package:mamba/registry.dart';
import 'package:test/test.dart';

import 'fixtures.dart' show TestCommand, TestGroupCommand, stripAnsi;

CommandRegistry _registry(List<Option<Object?>> options) =>
    CommandRegistry.create('tool', 'Test tool.', options: options);

void main() {
  test(
    'metadata and converters distinguish path/URL without disclosing defaults',
    () {
      final text = 'https://example.com/private?token=fixture-private';
      final registry = _registry([
        PathOption.withDefault('file', defaultValue: './output', short: 'f'),
        UrlOption.withDefault(
          'url',
          defaultValue: UrlValue.parse(text),
          short: 'u',
        ),
        RepeatablePathOption('include', unique: true),
        RepeatableUrlOption.withDefault(
          'mirrors',
          unique: true,
          defaultValue: [UrlValue.parse(text)],
        ),
        const PathOption('hidden-path', hidden: true),
        const UrlOption('hidden-url', hidden: true),
      ]);
      final record = registry.toRecord();
      expect(record.options!.map((item) => item.valueType), [
        'path',
        'url',
        'path',
        'url',
        'path',
        'url',
      ]);
      expect(record.options![0].defaultValue, './output');
      expect(record.options![1].defaultValue, '[URL]');
      expect(record.options![2].unique, isTrue);
      expect(record.options![2].repeatable, isTrue);
      expect(record.options![3].defaultValue, '[URL]');
      expect(record.options![0].pattern, isNull);
      final outputs = [
        stripAnsi(MambaHelpFormatter().format(registry)),
        ToBashCompletionConverter(record).convert(),
        ToZshCompletionConverter(record).convert(),
        ToFishCompletionConverter(record).convert(),
        ToPowerShellCompletionConverter(record).convert(),
        CarapaceSpecConverter(record).convert(),
      ];
      for (final output in outputs) {
        expect(output, contains('file'));
        expect(output, contains('url'));
        expect(output, isNot(contains('fixture-private')));
      }
      // Shell routing can retain hidden options; Carapace marks them with &.
      // Neither representation means the spelling is advertised as a candidate.
      expect(outputs.first, isNot(contains('hidden-path')));
      expect(outputs.first, isNot(contains('hidden-url')));
      expect(outputs.last, contains('--hidden-path?&='));
      expect(outputs.last, contains('--hidden-url?&='));
      expect(
        CarapaceSpecConverter(record).convert(),
        isNot(contains(r'$files')),
      );
    },
  );

  test('compatible propagation overrides preserve both retained handles', () {
    final inheritedPath = PathOption('path');
    final inheritedUrl = RepeatableUrlOption('url');
    final localPath = PathOption('path');
    final localUrl = RepeatableUrlOption('url');
    final registry = CommandRegistry.create(
      'tool',
      'Tool.',
      commands: [
        TestGroupCommand(
          'group',
          [
            TestCommand('child', 'Child.', options: [localPath, localUrl]),
          ],
          'Group.',
          propagatedOptions: [inheritedPath, inheritedUrl],
        ),
      ],
    );
    final values = Parser(registry).parse([
      'group',
      '--path=./input',
      'child',
      '--url=https://example.com',
    ]).$2;
    expect(values(inheritedPath), './input');
    expect(values(localPath), './input');
    expect(values(inheritedUrl)?.single.original, 'https://example.com');
    expect(values(localUrl), values(inheritedUrl));
  });

  test('same String output cannot override path semantics with plain text', () {
    for (final replacement in <Option<Object?>>[
      StringOption('path'),
      RepeatablePathOption('path'),
      UrlOption('path'),
      PathOption.required('path'),
    ]) {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool.',
          commands: [
            TestGroupCommand(
              'group',
              [
                TestCommand('child', 'Child.', options: [replacement]),
              ],
              'Group.',
              propagatedOptions: [PathOption('path')],
            ),
          ],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    }
  });

  test('required forms reject omission and invalid repeated occurrences', () {
    for (final option in <Option<Object?>>[
      PathOption.required('input'),
      UrlOption.required('input'),
      RepeatablePathOption.required('input'),
      RepeatableUrlOption.required('input'),
    ]) {
      final parser = Parser(_registry([option]));
      expect(() => parser.parse([]), throwsA(isA<MambaParseException>()));
      expect(parser.parse(['--help']).help, isTrue);
    }
    final parser = Parser(
      _registry([RepeatablePathOption('path'), RepeatableUrlOption('url')]),
    );
    expect(
      () => parser.parse(['--path=./ok', r'--path=C:\NUL']),
      throwsA(isA<MambaParseException>()),
    );
    expect(
      () => parser.parse(['--url=https://example.com', '--url=not-a-url']),
      throwsA(isA<MambaParseException>()),
    );
  });

  test(
    'supply syntax, scalar last occurrence and repeated order are unchanged',
    () {
      final path = PathOption('path', short: 'p');
      final url = UrlOption('url', short: 'u');
      final paths = RepeatablePathOption('paths', short: 'i');
      final urls = RepeatableUrlOption('urls', short: 'm');
      final values = Parser(_registry([path, url, paths, urls])).parse([
        '-p',
        './first',
        '--path=./last',
        '--url',
        'ftp://example.com/first',
        '-u=https://example.com/last',
        '-i=--help',
        '--paths',
        './two',
        '--paths=./two',
        '-m',
        'https://example.com/a',
        '--urls=https://example.com/a',
      ]).$2;
      expect(values(path), './last');
      expect(values(url)?.original, 'https://example.com/last');
      expect(values(paths), ['--help', './two', './two']);
      expect(values(urls)?.map((value) => value.original), [
        'https://example.com/a',
        'https://example.com/a',
      ]);
      expect(() => values(paths)!.clear(), throwsUnsupportedError);
      expect(() => values(urls)!.clear(), throwsUnsupportedError);
    },
  );

  test('fallback lists are copied and optional unique lists reject exact duplicates', () {
    final originalPaths = ['./fallback'];
    final originalUrls = [UrlValue.parse('https://example.com/fallback')];
    final paths = RepeatablePathOption.withDefault(
      'paths',
      defaultValue: originalPaths,
    );
    final urls = RepeatableUrlOption.withDefault(
      'urls',
      defaultValue: originalUrls,
    );
    originalPaths.clear();
    originalUrls.clear();
    final values = Parser(_registry([paths, urls])).parse([]).$2;
    expect(values(paths), ['./fallback']);
    expect(values(urls).single.original, 'https://example.com/fallback');
    expect(() => values(paths).clear(), throwsUnsupportedError);
    expect(() => values(urls).clear(), throwsUnsupportedError);
    final emptyPaths = RepeatablePathOption.withDefault(
      'paths',
      defaultValue: [],
    );
    final emptyUrls = RepeatableUrlOption.withDefault('urls', defaultValue: []);
    final empty = Parser(_registry([emptyPaths, emptyUrls])).parse([]).$2;
    expect(empty(emptyPaths), isEmpty);
    expect(empty(emptyUrls), isEmpty);
  });

  test('extended filesystem paths reject empty interior components', () {
    final path = PathOption('path');
    final parser = Parser(_registry([path]));
    for (final text in [
      r'\\?\C:\a\\b',
      r'\\?\C:\\a',
      r'\\?\C:\a\\',
      r'\\?\UNC\server\share\a\\b',
      r'\\?\UNC\server\share\\a',
      r'\\?\UNC\server\share\\',
    ]) {
      expect(
        () => parser.parse(['--path=$text']),
        throwsA(isA<MambaParseException>()),
      );
      expect(
        () => _registry([PathOption.withDefault('path', defaultValue: text)]),
        throwsA(isA<MambaRegistryError>()),
      );
    }
    for (final text in [
      r'\\?\C:\',
      r'\\?\C:\a\',
      r'\\?\UNC\server\share',
      r'\\?\UNC\server\share\',
      r'\\?\UNC\server\share\a\',
    ]) {
      expect(parser.parse(['--path=$text']).$2(path), text);
    }
  });

  test(
    'Windows device-name checks preserve significant Unicode whitespace',
    () {
      final path = PathOption('path');
      final parser = Parser(_registry([path]));
      for (final text in [
        'C:\\NUL\u00a0.txt',
        'C:\\COM1\u2003.txt',
        'C:\\NUL\u00a0',
        'C:\\report\u00a0.txt',
      ]) {
        expect(parser.parse(['--path=$text']).$2(path), text);
        final fallback = PathOption.withDefault('path', defaultValue: text);
        expect(Parser(_registry([fallback])).parse([]).$2(fallback), text);
      }
      expect(
        () => parser.parse(['--path=C:\\NUL .txt']),
        throwsA(isA<MambaParseException>()),
      );
    },
  );

  test(
    'path inference preserves ambiguous POSIX and extended Windows spellings',
    () {
      final option = PathOption('path');
      final parser = Parser(_registry([option]));
      for (final text in [
        'CON',
        ' ',
        '"literal quotes"',
        '/tmp/tab\tnewline\n',
        r'/tmp/folder\bad:name',
        r'./folder\bad:name',
        r'../folder\bad:name',
        r'$HOME/reports',
        r'%USERPROFILE%\reports',
        r'C:\reports/2026\report.txt',
        r'C:report.txt',
        'C:',
        r'\\?\C:\NUL.txt',
        r'\\?\C:\trailing.',
        '\\\\?\\C:\\trailing ',
        r'\\?\unc\server\share\trailing.',
        '/tmp/${'long' * 300}/file',
        'C:\\${'long' * 300}\\file',
      ]) {
        expect(parser.parse(['--path=$text']).$2(option), text);
      }
    },
  );

  test(
    'URL parse failures and duplicate errors never advertise raw values',
    () {
      final sensitive = 'https://example.com/?token=fixture-sensitive';
      for (final option in <Option<Object?>>[
        UrlOption('url'),
        UrlOption.required('url'),
        RepeatableUrlOption('url'),
        RepeatableUrlOption.required('url'),
      ]) {
        expect(
          () => Parser(_registry([option])).parse(['--url=$sensitive%']),
          throwsA(
            isA<MambaParseException>().having(
              (error) => error.toString(),
              'safe error',
              allOf(
                isNot(contains('fixture-sensitive')),
                isNot(contains('example.com')),
              ),
            ),
          ),
        );
      }
      for (final option in <Option<Object?>>[
        RepeatableUrlOption.required('url', unique: true),
        RepeatableUrlOption.withDefault('url', unique: true, defaultValue: []),
      ]) {
        expect(
          () =>
              Parser(_registry([option]))
                  .parse(['--url=$sensitive', '--url=$sensitive']),
          throwsA(isA<MambaParseException>()),
        );
      }
    },
  );

  test('seeded generated paths and URLs preserve text and reject invalid mutations', () {
    final random = Random(7751);
    final path = PathOption('path');
    final url = UrlOption('url');
    final parser = Parser(_registry([path, url]));
    const letters = 'abcdefghijklmnopqrstuvwxyz0123456789';
    String word() => List.generate(
      12,
      (_) => letters[random.nextInt(letters.length)],
    ).join();
    for (var index = 0; index < 200; index++) {
      final name = word();
      final posix = '/tmp/$name/資料 with spaces.txt';
      final windows = 'C:\\$name\\資料 with spaces.txt';
      final port = random.nextInt(65536);
      final text =
          'test+v1://h-$name.example:$port/a%2Fb?tag=$name&tag=&x=%2B#part';
      expect(parser.parse(['--path=$posix']).$2(path), posix);
      expect(parser.parse(['--path=$windows']).$2(path), windows);
      expect(parser.parse(['--url=$text']).$2(url)?.original, text);
      expect(
        () => parser.parse(['--path=$windows\u0000']),
        throwsA(isA<MambaParseException>()),
      );
      expect(
        () => parser.parse(['--url=$text%GG']),
        throwsA(isA<MambaParseException>()),
      );
    }
  });
}
