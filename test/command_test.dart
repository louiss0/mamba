import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:mamba/command.dart';
import 'package:mamba/errors.dart';
import 'package:mamba/context.dart';
import 'package:mamba/executor.dart';
import 'package:mamba/help_formatter.dart';
import 'package:mamba/integrations.dart';
import 'package:mamba/parser.dart';
import 'package:mamba/registry.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import 'fixtures.dart';
import 'fixtures.dart' as fixtures show TestCommand, TestGroupCommand;

final class TestGroupCommand extends GroupCommand {
  @override
  final String name;

  @override
  String get shortDescription => "This is a test command";

  new(
    this.name,
    super.commands, {
    super.defaultSubCommandPath,
    super.variadic,
    super.aliases,
  }) : super(
         longDescription: '',
         mandatoryPositionals: null,
         discretionaryPositionals: null,
         flags: null,
         options: null,
         pairedOptions: null,
         accessors: null,
       );

  FutureOr<String?> runChildAtPath(List<String> commandPath) {
    return callChildRun(commandPath, valueOfWithoutValues, const []);
  }
}

final class TestCommand extends Command {
  new(this.name);

  @override
  final String name;

  @override
  String get shortDescription => 'A test command.';

  @override
  String run(ValueOf valueOf, List<String> args) => '';
}

enum OutputFormat { yaml, json }

final class _VariadicCommand extends Command {
  new({super.variadic});

  @override
  String get name => 'tool';

  @override
  String get shortDescription => 'A test command.';

  @override
  String run(ValueOf valueOf, List<String> args) => '';
}

final class TestChildGroupCommand extends GroupCommand {
  new(this.name, super.commands, {super.aliases, super.defaultSubCommandPath})
    : super();

  var runCount = 0;

  @override
  final String name;

  @override
  String get shortDescription => 'A test group.';

  @override
  FutureOr<String?> run(ValueOf valueOf, List<String> args) {
    runCount++;
    return super.run(valueOf, args);
  }
}

final valueOfWithoutValues = Parser(CommandRegistry.create('tool', 'Tool.'))
    .parse([])
    .$2;

String stripAnsi(String value) =>
    value.replaceAll(RegExp(r'\x1B\[[0-9;]*m'), '');

/// A child command that renders under its own name in help.
final class _NamedCommand extends Command {
  new(this.name, this.shortDescription);

  @override
  final String name;

  @override
  final String shortDescription;

  @override
  String run(ValueOf valueOf, List<String> args) => '';
}

/// A real command that records having run, for paths that must not be mocks.
final class _RecordingCommand extends Command {
  new(this.name);

  @override
  final String name;

  var ran = false;
  var runCount = 0;

  @override
  String get shortDescription => 'Records having run.';

  @override
  String run(ValueOf valueOf, List<String> args) {
    ran = true;
    runCount++;
    return '';
  }
}

final class _DirectRunProbe extends Command with HookRunner {
  new(this.input)
    : super(aliases: const [Alias('leaf-alias')], options: [input]);

  final RequiredOption<String> input;
  final events = <String>[];
  ValueOf? reader;
  List<String>? trailing;

  @override
  String get name => 'leaf';
  @override
  String get shortDescription => 'Probe direct calls.';
  @override
  void preRun(
    ValueOf valueOf,
    MambaReadContext context,
    ProcessedStandardInput? input,
  ) {
    events.add('pre');
  }

  @override
  String run(ValueOf valueOf, List<String> args) {
    events.add('run');
    reader = valueOf;
    trailing = args;
    return '${valueOf(input)}:${args.join(',')}';
  }

  @override
  void postRun(ValueOf valueOf, MambaReadContext context) {
    events.add('post');
  }
}

/// Records which registry it was asked to render.
final class _RecordingHelpFormatter extends HelpFormatter {
  final formatted = <CommandRegistry>[];

  @override
  String format(CommandRegistry registry) {
    formatted.add(registry);
    return 'recorded help';
  }

  @override
  void formatLongDescription(StringBuffer buffer, String longDescription) {}
}

ValueOf createCompletionInputs(ShellCompletion shell, {String? path}) {
  final registry = CommandRegistry.create(
    'tool',
    'Tool.',
    mandatoryPositionals: [CompletionCommand.shellInput],
    discretionaryPositionals: [CompletionCommand.pathInput],
    flags: [CompletionCommand.forceInput],
  );
  return Parser(registry).parse([shell.name, ?path]).$2;
}

/// Records where a completion command was told to write and what it generated.
final class _RecordingWriter {
  new(this.paths, this.contents);

  final List<String> paths;
  final List<String>? contents;

  void write(String path, String script) {
    paths.add(path);
    contents?.add(script);
  }
}

final class TestCompletionCommand extends CompletionCommand {
  static const commandName = 'rig';

  final List<String> createdPaths;
  final List<String> createdContents;

  new(this.createdPaths, [List<String>? contents])
    : createdContents = contents ?? <String>[],
      // Keep the test isolated from the real filesystem.
      super.preset(createFile: _RecordingWriter(createdPaths, contents).write) {
    registryRecord = CommandRegistry.create(
      commandName,
      'A test command.',
    ).toRecord();
  }
}

// Literal acceptance examples for the separately approved file/folder shapes.
const _fileForms = <String, String>{
  'POSIX root child': '/config.yaml',
  'POSIX absolute': '/etc/mamba/config.yaml',
  'relative filename': 'config.yaml',
  'nested relative': 'configs/dev/config.yaml',
  'current directory': './config.yaml',
  'parent directory': '../configs/config.yaml',
  'dot-prefixed filename': '.report.txt',
  'multiple extensions': '/var/log/mamba/report.tar.gz',
  'hidden entries': '.config/mamba/.settings.json',
  'spaces': '/home/Ada/My Documents/report final.txt',
  'Unicode': '/home/用户/資料/résumé.txt',
  'POSIX literal backslash': r'/tmp/literal\name.txt',
  'POSIX punctuation': '/tmp/report:final?.txt',
  'unexpanded home': '~/Downloads/report.txt',
  'Windows absolute': r'C:\Users\Ada\report.txt',
  'Windows forward slashes': 'C:/Users/Ada/report.txt',
  'Windows drive relative': r'C:reports\report.txt',
  'Windows drive root child': r'C:\report.txt',
  'Windows current drive rooted': r'\reports\report.txt',
  'Windows current directory': r'.\reports\report.txt',
  'Windows parent directory': r'..\reports\report.txt',
  'UNC file': r'\\server\share\reports\report.txt',
  'UNC share child': r'\\server\share\report.txt',
  'extended drive': r'\\?\C:\very-long\reports\report.txt',
  'extended UNC': r'\\?\UNC\server\share\reports\report.txt',
};

const _folderForms = <String, String>{
  'POSIX root': '/',
  'POSIX absolute': '/etc/mamba/',
  'relative folder': 'configs/',
  'nested relative': 'configs/dev/',
  'current directory': './',
  'parent directory': '../',
  'navigation components': './configs/../reports/',
  'dots in folder names': '/var/log/mamba.v1/',
  'hidden entries': '.config/mamba/',
  'spaces': '/home/Ada/My Documents/',
  'Unicode': '/home/用户/資料/',
  'POSIX literal backslash': r'/tmp/literal\name/',
  'POSIX punctuation': '/tmp/report:final?/',
  'unexpanded home': '~/Downloads/',
  'Windows absolute': r'C:\Users\Ada\',
  'Windows forward slashes': 'C:/Users/Ada/',
  'Windows drive relative': r'C:reports\',
  'Windows drive root': r'C:\',
  'Windows current drive rooted': r'\reports\',
  'Windows current directory': r'.\reports\',
  'Windows parent directory': r'..\reports\',
  'UNC folder': r'\\server\share\reports\',
  'UNC root': r'\\server\share\',
  'extended drive': r'\\?\C:\very-long\reports\',
  'extended UNC': r'\\?\UNC\server\share\reports\',
};

Map<String, String> get _urlForms {
  // Synthetic user-info constructed here; no real credentials in fixtures.
  final userInfo =
      '${Uri.encodeComponent('fixture-user')}:'
      '${Uri.encodeComponent('fixture-credential')}';
  final encodedInfo =
      '${Uri.encodeComponent('fixture-user')}:'
      '${Uri.encodeComponent('fixture@credential:part')}';
  return {
    'HTTPS empty path': 'https://example.com',
    'HTTP root': 'http://example.com/',
    'FTP': 'ftp://files.example.com/releases/mamba.zip',
    'SSH username': 'ssh://git@example.com/project/repo.git',
    'custom scheme': 'mamba+v1://service.example.com/resource',
    'localhost port': 'http://localhost:8080/health',
    'single label': 'https://build-server/status',
    'nested host': 'https://api.eu-west.example.com/v1',
    'punycode': 'https://xn--bcher-kva.example/catalog',
    'IPv4': 'http://192.0.2.10/status',
    'IPv6': 'https://[2001:db8::1]/status',
    'boundary port': 'https://example.com:65535/status',
    'credentials': 'https://$userInfo@example.com/private',
    'encoded user info': 'https://$encodedInfo@example.com/private',
    'directory URL': 'https://example.com/docs/reference/',
    'encoded path': 'https://example.com/files/a%2Fb%20c.txt',
    'Unicode URL components': 'https://example.com/日本語?q=café#概要',
    'dot segments': 'https://example.com/a/../b/./c',
    'single query': 'https://example.com/search?q=mamba',
    'ordered query': 'https://example.com/search?q=mamba&page=2&sort=name',
    'repeated query keys': 'https://example.com/search?tag=dart&tag=cli',
    'empty query fields': 'https://example.com/search?flag&empty=&q=mamba',
    'encoded query':
        'https://example.com/search?q=a+b&literal=%2B&next=%2Fdocs%3Fx%3D1',
    'fragment': 'https://example.com/docs#installation',
    'combined components':
        'custom+v1://$encodedInfo@[2001:db8::1]:8443/a%2Fb?tag=one&tag=two&empty=#section-2',
  };
}

CommandRegistry _pathUrlRegistry(List<Option<Object?>> options) =>
    CommandRegistry.create('tool', 'Test tool.', options: options);

Parser _pathUrlParser(List<Option<Object?>> options) =>
    Parser(_pathUrlRegistry(options));

Parser _typedPositionalParser({
  List<MandatoryPositional<Object?>> mandatory = const [],
  List<DiscretionaryPositional<Object?>> discretionary = const [],
}) => Parser(
  CommandRegistry.create(
    'tool',
    'Typed positionals.',
    commands: [
      fixtures.TestCommand(
        'read',
        'Read values.',
        mandatoryPositionals: mandatory,
        discretionaryPositionals: discretionary,
      ),
    ],
  ),
);

void main() {
  test('retains authored manual page metadata', () {
    const page = AuthoredManualPage(
      name: 'rig-config',
      section: ManualSection.fileFormats,
      shortDescription: 'Configuration format.',
      longDescription: 'Detailed format rules.',
      examples: [DocumentationExample(literal: 'deploy: production')],
      environmentVariables: [
        DocumentationEnvironmentVariable('RIG_CONFIG', 'Config override.'),
      ],
      files: [DocumentationFile('rig.yaml', 'Configuration file.')],
      additionalSections: [DocumentationSection('SCHEMA', 'Schema rules.')],
    );

    expect(page.name, 'rig-config');
    expect(page.section, ManualSection.fileFormats);
    expect(page.shortDescription, 'Configuration format.');
    expect(page.longDescription, 'Detailed format rules.');
    expect(page.examples, hasLength(1));
    expect(page.environmentVariables, hasLength(1));
    expect(page.files, hasLength(1));
    expect(page.additionalSections, hasLength(1));
    expect(page.seeAlso, isNull);
  });

  test('retains semantic documentation blocks and inline roles', () {
    const section = DocumentationSection.blocks('AUTHENTICATION', [
      DocumentationBlock.paragraph([
        DocumentationInline.text('Use '),
        DocumentationInline.strong('--token'),
        DocumentationInline.hyperlink('Guide', 'https://example.com/guide'),
      ]),
      DocumentationBlock.literal('rig deploy --token secret'),
      DocumentationBlock.bulletList([
        DocumentationListItem([
          DocumentationBlock.paragraph([DocumentationInline.text('Prepare')]),
        ]),
      ]),
    ]);

    final typed = section as BlockDocumentationSection;
    expect(typed.title, 'AUTHENTICATION');
    expect(typed.blocks, hasLength(3));
    final paragraph = typed.blocks.first as ParagraphDocumentationBlock;
    expect(paragraph.inlines.first, isA<TextDocumentationInline>());
    expect(paragraph.inlines[1], isA<StrongDocumentationInline>());
    expect(paragraph.inlines.last, isA<HyperlinkDocumentationInline>());
    expect(typed.blocks[1], isA<LiteralDocumentationBlock>());
    expect(typed.blocks.last, isA<BulletListDocumentationBlock>());
  });

  group('Numeric positionals', () {
    test('all scalar presence forms share conversion and omission rules', () {
      final requiredInt = IntPositional.required(
        'count',
        range: (min: -2, max: 2),
      );
      final optionalDouble = DoublePositional.optional(
        'ratio',
        range: (min: -1, max: 1),
      );
      final defaultInt = IntPositional.withDefault('count', defaultValue: 2);
      final supplied = _typedPositionalParser(
        mandatory: [requiredInt],
        discretionary: [optionalDouble],
      ).parse(['read', '-2', '-0.5']);
      expect(supplied.$2(requiredInt), -2);
      expect(supplied.$2(optionalDouble), -0.5);
      expect(
        _typedPositionalParser(discretionary: [optionalDouble])
            .parse(['read'])
            .$2(optionalDouble),
        isNull,
      );
      expect(
        _typedPositionalParser(discretionary: [defaultInt])
            .parse(['read'])
            .$2(defaultInt),
        2,
      );
      expect(
        _typedPositionalParser(discretionary: [defaultInt])
            .parse(['read', '1'])
            .$2(defaultInt),
        1,
      );
    });

    test(
      'all repeated forms are typed, optional or defaulted immutable lists',
      () {
        final optionalInts = RepeatedIntPositional.optional('counts', max: 2);
        final defaultInts = RepeatedIntPositional.withDefault(
          'counts',
          max: 2,
          defaultValue: [1, 2],
        );
        final optionalDoubles = RepeatedDoublePositional.optional(
          'ratios',
          max: 2,
        );
        final requiredInts = RepeatedIntPositional.required('counts', max: 2);
        final requiredDoubles = RepeatedDoublePositional.required(
          'ratios',
          max: 2,
        );
        for (final input in <DiscretionaryPositional<Object?>>[
          optionalInts,
          optionalDoubles,
        ]) {
          expect(
            _typedPositionalParser(discretionary: [input])
                .parse(['read'])
                .$2(input),
            isNull,
          );
        }
        expect(
          _typedPositionalParser(discretionary: [optionalInts])
              .parse(['read', '-1', '2'])
              .$2(optionalInts),
          [-1, 2],
        );
        expect(
          _typedPositionalParser(discretionary: [optionalDoubles])
              .parse(['read', '-0.5', '1'])
              .$2(optionalDoubles),
          [-0.5, 1.0],
        );
        final defaults = _typedPositionalParser(discretionary: [defaultInts])
            .parse(['read'])
            .$2(defaultInts);
        expect(defaults, [1, 2]);
        expect(() => defaults.clear(), throwsUnsupportedError);
        expect(
          _typedPositionalParser(discretionary: [defaultInts])
              .parse(['read', '3'])
              .$2(defaultInts),
          [3],
        );
        expect(
          _typedPositionalParser(mandatory: [requiredInts])
              .parse(['read', '1'])
              .$2(requiredInts),
          [1],
        );
        expect(
          _typedPositionalParser(mandatory: [requiredDoubles])
              .parse(['read', '0.5'])
              .$2(requiredDoubles),
          [0.5],
        );
      },
    );
    test(
      'repeated numeric families have independent token and value bounds',
      () {
        const counts = RepeatedIntPositional(
          'counts',
          max: 3,
          range: (min: 1, max: 5),
          unique: true,
        );
        final end = DoublePositional.required('end', range: (min: 0, max: 1));
        final result = _typedPositionalParser(mandatory: [counts, end])
            .parse(['read', '2', '3', '0.5']);
        final List<int> values = result.$2(counts);
        expect(values, [2, 3]);
        expect(counts.max, 3);
        expect(counts.range?.max, 5);
        expect(result.$2(end), 0.5);
        expect(() => values.add(4), throwsUnsupportedError);
        final ratios = RepeatedDoublePositional.withDefault(
          'ratios',
          max: 3,
          range: (min: 0, max: 1),
          step: 0.25,
          defaultValue: [0.25, 0.5],
        );
        final defaults = _typedPositionalParser(discretionary: [ratios])
            .parse(['read'])
            .$2(ratios);
        expect(defaults, [0.25, 0.5]);
        expect(() => defaults.clear(), throwsUnsupportedError);
      },
    );
    test('integer and decimal forms preserve omission and typed defaults', () {
      final optional = IntPositional.optional('count');
      final defaulted = DoublePositional.withDefault(
        'ratio',
        defaultValue: 0.5,
        range: (min: 0, max: 1),
        step: 0.25,
      );
      final result = _typedPositionalParser(
        discretionary: [optional, defaulted],
      ).parse(['read']);
      final int? count = result.$2(optional);
      final double ratio = result.$2(defaulted);
      expect(count, isNull);
      expect(ratio, 0.5);
      const required = DoublePositional('ratio');
      expect(
        _typedPositionalParser(mandatory: [required])
            .parse(['read', '1.25'])
            .$2(required),
        1.25,
      );
    });
    test('required integers are typed retained handles', () {
      const count = IntPositional('count', range: (min: 1, max: 4));
      final result = _typedPositionalParser(mandatory: [count])
          .parse(['read', '3']);
      final int value = result.$2(count);
      expect(value, 3);
    });
  });

  group('Repeated positional maxima', () {
    test('retains a const-friendly maximum rather than an exact arity', () {
      const input = RepeatedStringPositional('files', max: 3);
      final registry = CommandRegistry.create(
        'tool',
        'Tool.',
        commands: [
          fixtures.TestCommand('read', 'Read.', mandatoryPositionals: [input]),
        ],
      );
      expect(input.max, 3);
      expect(registry.toRecord().commands!.single.positionals!.single.max, 3);
      expect(Parser(registry).parse(['read', 'one']).$2(input), ['one']);
    });
  });

  group('Alias', () {
    test('retains the spelling and optional deprecation metadata', () {
      const current = Alias('check-out');
      const legacy = Alias('old_checkout', deprecated: true);
      expect(current.name, 'check-out');
      expect(current.deprecated, isFalse);
      expect(legacy.name, 'old_checkout');
      expect(legacy.deprecated, isTrue);
    });
  });

  registerFallbackValue(valueOfWithoutValues);

  group('Path regex metadata', () {
    test('all path declaration forms expose shared regex data', () {
      for (final (syntax, declarations) in <(RegExp, List<InputDefinition>)>[
        (
          PathValidated.syntax,
          [
            const PathOption('path'),
            PathOption.required('path'),
            PathOption.withDefault('path', defaultValue: 'input'),
            const RepeatablePathOption('path'),
            RepeatablePathOption.required('path'),
            RepeatablePathOption.withDefault('path', defaultValue: ['input']),
          ],
        ),
        (
          FilePathValidated.syntax,
          [
            const FilePathOption('file'),
            FilePathOption.required('file'),
            FilePathOption.withDefault('file', defaultValue: 'input.txt'),
            const RepeatableFilePathOption('file'),
            RepeatableFilePathOption.required('file'),
            RepeatableFilePathOption.withDefault(
              'file',
              defaultValue: ['input.txt'],
            ),
            const FilePathPositional('file'),
            FilePathPositional.optional('file'),
            FilePathPositional.withDefault('file', defaultValue: 'input.txt'),
            const RepeatedFilePathPositional('file'),
            RepeatedFilePathPositional.optional('file'),
            RepeatedFilePathPositional.withDefault(
              'file',
              defaultValue: ['input.txt'],
            ),
          ],
        ),
        (
          FolderPathValidated.syntax,
          [
            const FolderPathOption('folder'),
            FolderPathOption.required('folder'),
            FolderPathOption.withDefault('folder', defaultValue: 'input/'),
            const RepeatableFolderPathOption('folder'),
            RepeatableFolderPathOption.required('folder'),
            RepeatableFolderPathOption.withDefault(
              'folder',
              defaultValue: ['input/'],
            ),
            const FolderPathPositional('folder'),
            FolderPathPositional.optional('folder'),
            FolderPathPositional.withDefault('folder', defaultValue: 'input/'),
            const RepeatedFolderPathPositional('folder'),
            RepeatedFolderPathPositional.optional('folder'),
            RepeatedFolderPathPositional.withDefault(
              'folder',
              defaultValue: ['input/'],
            ),
          ],
        ),
      ]) {
        for (final declaration in declarations) {
          expect(declaration, isA<RegExpValidated>());
          expect(
            identical((declaration as RegExpValidated).regex, syntax),
            isTrue,
          );
        }
      }
    });
  });

  group('Retained declaration configuration', () {
    test(
      'choice families retain caller lists and permit const declarations',
      () {
        final choices = [OutputFormat.yaml, OutputFormat.json];
        final declarations = <InputDefinition>[
          ChoicePositional('format', choices: choices),
          ChoicePositional.optional('format', choices: choices),
          ChoicePositional.withDefault(
            'format',
            choices: choices,
            defaultValue: OutputFormat.yaml,
          ),
          RepeatedChoicePositional('format', choices: choices),
          RepeatedChoicePositional.optional('format', choices: choices),
          RepeatedChoicePositional.withDefault(
            'format',
            choices: choices,
            defaultValue: [OutputFormat.yaml],
          ),
          ChoiceOption('format', choices: choices),
          ChoiceOption.required('format', choices: choices),
          ChoiceOption.withDefault(
            'format',
            choices: choices,
            defaultValue: OutputFormat.yaml,
          ),
          RepeatableChoiceOption('format', choices),
          RepeatableChoiceOption.required('format', choices),
          RepeatableChoiceOption.withDefault(
            'format',
            choices,
            defaultValue: [OutputFormat.yaml],
          ),
          PairChoiceOption('format', choices: choices),
          AccessorChoiceOption('format', choices: choices),
          AccessorChoiceOption.required('format', choices: choices),
          AccessorChoiceOption.withDefault(
            'format',
            choices: choices,
            defaultValue: OutputFormat.yaml,
          ),
        ];
        for (final input in declarations) {
          expect(
            identical((input as ChoiceValidated).choices, choices),
            isTrue,
          );
        }
        const scalar = ChoiceOption('format', choices: [OutputFormat.yaml]);
        const repeated = RepeatableChoiceOption('format', [OutputFormat.yaml]);
        const positional = RepeatedChoicePositional(
          'format',
          choices: [OutputFormat.yaml],
          max: 2,
        );
        const file = RepeatableFilePathOption(
          'file',
          suffixes: ['.txt', '.mod'],
        );
        const files = RepeatedFilePathPositional(
          'files',
          suffixes: ['.txt'],
          max: 2,
        );
        const variadic = ChoiceVariadic(choices: [OutputFormat.yaml]);
        expect([
          scalar,
          repeated,
          positional,
          file,
          files,
          variadic,
        ], hasLength(6));
      },
    );
    test('all repeated default families retain their supplied lists', () {
      final strings = ['a.txt'];
      final folders = ['output/'];
      final integers = [1];
      final decimals = [0.5];
      final choices = [OutputFormat.yaml];
      final urls = [UrlValue.parse('https://example.com')];
      for (final (input, defaults) in <(InputDefinition, Object)>[
        (
          RepeatableStringOption.withDefault('input', defaultValue: strings),
          strings,
        ),
        (
          RepeatableFilePathOption.withDefault('input', defaultValue: strings),
          strings,
        ),
        (
          RepeatableFolderPathOption.withDefault(
            'input',
            defaultValue: folders,
          ),
          folders,
        ),
        (
          RepeatablePathOption.withDefault('input', defaultValue: strings),
          strings,
        ),
        (
          RepeatableIntOption.withDefault('input', defaultValue: integers),
          integers,
        ),
        (
          RepeatableDoubleOption.withDefault('input', defaultValue: decimals),
          decimals,
        ),
        (
          RepeatableChoiceOption.withDefault(
            'input',
            OutputFormat.values,
            defaultValue: choices,
          ),
          choices,
        ),
        (RepeatableUrlOption.withDefault('input', defaultValue: urls), urls),
        (
          RepeatedFilePathPositional.withDefault(
            'input',
            defaultValue: strings,
          ),
          strings,
        ),
        (
          RepeatedFolderPathPositional.withDefault(
            'input',
            defaultValue: folders,
          ),
          folders,
        ),
        (RepeatedUrlPositional.withDefault('input', defaultValue: urls), urls),
        (
          RepeatedChoicePositional.withDefault(
            'input',
            choices: OutputFormat.values,
            defaultValue: choices,
          ),
          choices,
        ),
      ]) {
        expect(
          identical((input as DefaultValue).defaultValue, defaults),
          isTrue,
        );
      }
    });
    test(
      'groups, accessors and command configuration retain the supplied lists',
      () {
        final members = <PairOption<String>>[
          PairStringOption('left'),
          PairStringOption('right'),
        ];
        final pair = PairedOptions(members);
        final selected = SelectedOptions(members);
        expect(identical(pair.options, members), isTrue);
        expect(identical(selected.options, members), isTrue);
        final leaves = <AccessorOption>[AccessorStringOption('host')];
        final accessor = AccessorListOption('config', leaves);
        expect(identical(accessor.options, leaves), isTrue);
        final aliases = [Alias('r')];
        final flags = <Flag<Object?>>[const BooleanFlag('trace')];
        final options = <Option<Object?>>[const FilePathOption('file')];
        final inputs = <MandatoryPositional<Object?>>[
          const NormalPositional('input'),
        ];
        final accessors = [accessor];
        final conflicts = <String, List<String>>{};
        final exitStatuses = <DocumentationExitStatus>[
          const DocumentationExitStatus(2, 'Read failure.'),
        ];
        final examples = <DocumentationExample>[
          const DocumentationExample(literal: 'tool read input.txt'),
        ];
        final environmentVariables = <DocumentationEnvironmentVariable>[
          const DocumentationEnvironmentVariable('RIG_TOKEN', 'Access token.'),
        ];
        final files = <DocumentationFile>[
          const DocumentationFile('config.yaml', 'Configuration file.'),
        ];
        final references = <DocumentationReference>[
          DocumentationReference.manualPage(
            'tool-config',
            ManualSection.fileFormats,
          ),
        ];
        final additionalSections = <DocumentationSection>[
          const DocumentationSection('NOTES', 'Additional note.'),
        ];
        final command = fixtures.TestCommand(
          'read',
          'Read.',
          aliases: aliases,
          flags: flags,
          options: options,
          mandatoryPositionals: inputs,
          accessors: accessors,
          exitStatuses: exitStatuses,
          examples: examples,
          environmentVariables: environmentVariables,
          files: files,
          seeAlso: references,
          additionalSections: additionalSections,
          conflicts: conflicts,
        );
        expect(identical(command.aliases, aliases), isTrue);
        expect(identical(command.flags, flags), isTrue);
        expect(identical(command.options, options), isTrue);
        expect(identical(command.mandatoryPositionals, inputs), isTrue);
        expect(identical(command.accessors, accessors), isTrue);
        expect(identical(command.exitStatuses, exitStatuses), isTrue);
        expect(identical(command.examples, examples), isTrue);
        expect(
          identical(command.environmentVariables, environmentVariables),
          isTrue,
        );
        expect(identical(command.documentedFiles, files), isTrue);
        expect(identical(command.seeAlso, references), isTrue);
        expect(
          identical(command.additionalSections, additionalSections),
          isTrue,
        );
        expect(identical(command.conflicts, conflicts), isTrue);
        final commands = <Command>[command];
        final group = fixtures.TestGroupCommand(
          'group',
          commands,
          'Group.',
          propagatedFlags: flags,
          propagatedOptions: options,
          exitStatuses: exitStatuses,
          examples: examples,
          environmentVariables: environmentVariables,
          additionalSections: additionalSections,
        );
        expect(identical(group.commands, commands), isTrue);
        expect(identical(group.inheritedFlags, flags), isTrue);
        expect(identical(group.inheritedOptions, options), isTrue);
        expect(identical(group.exitStatuses, exitStatuses), isTrue);
        expect(identical(group.examples, examples), isTrue);
        expect(
          identical(group.environmentVariables, environmentVariables),
          isTrue,
        );
        expect(identical(group.additionalSections, additionalSections), isTrue);
        const constantPair = PairedOptions<int>([PairIntOption('a')]);
        const constantSelected = SelectedOptions<int>([PairIntOption('a')]);
        const constantAccessor = AccessorListOption('config', [
          AccessorIntOption('port'),
        ]);
        expect([
          constantPair,
          constantSelected,
          constantAccessor,
        ], hasLength(3));
      },
    );
    test('validation sees changes made before registration, without copying choices', () {
      final choices = [OutputFormat.yaml];
      final option = ChoiceOption('format', choices: choices);
      choices.add(OutputFormat.yaml);
      expect(
        () => CommandRegistry.create('tool', 'Tool.', options: [option]),
        throwsA(isA<MambaRegistryError>()),
      );
      final suffixes = ['.txt'];
      final file = FilePathOption('file', suffixes: suffixes);
      suffixes.add('.txt, .md');
      expect(
        () => CommandRegistry.create('tool', 'Tool.', options: [file]),
        throwsA(isA<MambaRegistryError>()),
      );
    });
  });

  group('Typed path and URL positionals', () {
    for (final (kind, forms) in [
      ('file', _fileForms),
      ('folder', _folderForms),
      ('url', _urlForms),
    ]) {
      group(kind, () {
        for (final entry in forms.entries) {
          test('preserves ${entry.key} at argv and default boundaries', () {
            final text = entry.value;
            final Object expected = kind == 'url' ? UrlValue.parse(text) : text;
            final MandatoryPositional<Object?> required = switch (kind) {
              'file' => FilePathPositional.required('input'),
              'folder' => FolderPathPositional.required('input'),
              _ => UrlPositional.required('input'),
            };
            final DiscretionaryPositional<Object?> defaulted = switch (kind) {
              'file' => FilePathPositional.withDefault(
                'input',
                defaultValue: text,
              ),
              'folder' => FolderPathPositional.withDefault(
                'input',
                defaultValue: text,
              ),
              _ => UrlPositional.withDefault(
                'input',
                defaultValue: UrlValue.parse(text),
              ),
            };
            expect(
              _typedPositionalParser(mandatory: [required])
                  .parse(['read', text])
                  .$2(required),
              expected,
            );
            expect(
              () =>
                  _typedPositionalParser(mandatory: [required]).parse(['read']),
              throwsA(isA<MambaParseException>()),
            );
            expect(
              _typedPositionalParser(discretionary: [defaulted])
                  .parse(['read'])
                  .$2(defaulted),
              expected,
            );
          });
        }
        test('optional omission and invalid input', () {
          final OptionalPositional<Object> optional = switch (kind) {
            'file' => FilePathPositional.optional('input'),
            'folder' => FolderPathPositional.optional('input'),
            _ => UrlPositional.optional('input'),
          };
          final parser = _typedPositionalParser(discretionary: [optional]);
          expect(parser.parse(['read']).$2(optional), isNull);
          final invalid = kind == 'file'
              ? 'folder/'
              : kind == 'folder'
              ? 'report.txt'
              : 'https://example.com:bad/?q=fixture-private';
          expect(
            () => parser.parse(['read', invalid]),
            throwsA(
              isA<MambaParseException>().having(
                (error) => error.message,
                'secret-safe error',
                isNot(contains('fixture-private')),
              ),
            ),
          );
        });
      });
    }
    test(
      'repeated forms use typed immutable lists and exact-value uniqueness',
      () {
        final url = UrlValue.parse('https://example.com/a');
        final otherUrl = UrlValue.parse('https://example.com/b');
        for (final (required, optional, defaulted, first, second) in [
          (
            RepeatedFilePathPositional.required('inputs', max: 3, unique: true),
            RepeatedFilePathPositional.optional('inputs', max: 3, unique: true),
            RepeatedFilePathPositional.withDefault(
              'inputs',
              max: 3,
              unique: true,
              defaultValue: ['fallback.txt'],
            ),
            'a.txt',
            'b.txt',
          ),
          (
            RepeatedFolderPathPositional.required(
              'inputs',
              max: 3,
              unique: true,
            ),
            RepeatedFolderPathPositional.optional(
              'inputs',
              max: 3,
              unique: true,
            ),
            RepeatedFolderPathPositional.withDefault(
              'inputs',
              max: 3,
              unique: true,
              defaultValue: ['fallback/'],
            ),
            'a/',
            'b/',
          ),
          (
            RepeatedUrlPositional.required('inputs', max: 3, unique: true),
            RepeatedUrlPositional.optional('inputs', max: 3, unique: true),
            RepeatedUrlPositional.withDefault(
              'inputs',
              max: 3,
              unique: true,
              defaultValue: [url],
            ),
            url.original,
            otherUrl.original,
          ),
        ]) {
          final parser = _typedPositionalParser(mandatory: [required]);
          final values =
              parser.parse(['read', first, second]).$2(required)
                  as List<Object?>;
          expect(
            values.map((value) => value is UrlValue ? value.original : value),
            [first, second],
          );
          expect(() => values.clear(), throwsUnsupportedError);
          expect(
            () => parser.parse(['read', first, first]),
            throwsA(isA<MambaParseException>()),
          );
          expect(
            () => parser.parse(['read']),
            throwsA(isA<MambaParseException>()),
          );
          expect(
            () => parser.parse(['read', first, second, first, second]),
            throwsA(isA<MambaParseException>()),
          );
          expect(
            _typedPositionalParser(discretionary: [optional])
                .parse(['read'])
                .$2(optional),
            isNull,
          );
          final fallbackParser = _typedPositionalParser(
            discretionary: [defaulted],
          );
          final fallback =
              fallbackParser.parse(['read']).$2(defaulted) as List<Object?>;
          expect(fallback.length, 1);
          expect(() => fallback.clear(), throwsUnsupportedError);
          final explicit =
              fallbackParser.parse(['read', second]).$2(defaulted)
                  as List<Object?>;
          expect(
            explicit.map((value) => value is UrlValue ? value.original : value),
            [second],
          );
          final suppliedOptional = _typedPositionalParser(
            discretionary: [optional],
          ).parse(['read', second]).$2(optional) as List<Object?>;
          expect(
            suppliedOptional.map(
              (value) => value is UrlValue ? value.original : value,
            ),
            [second],
          );
        }
      },
    );
    test('repeated constructors retain duplicates by default and reject nonpositive maxima', () {
      for (final (input, text) in <(MandatoryPositional<Object?>, String)>[
        (RepeatedFilePathPositional('inputs', max: 2), 'a.txt'),
        (RepeatedFolderPathPositional('inputs', max: 2), 'a/'),
        (RepeatedUrlPositional('inputs', max: 2), 'https://example.com'),
      ]) {
        expect(
          (_typedPositionalParser(
            mandatory: [input],
          ).parse(['read', text, text]).$2(input) as List).length,
          2,
        );
      }
      for (final create in <Positional<Object?> Function()>[
        () => RepeatedFilePathPositional('input', max: 0),
        () => RepeatedFolderPathPositional.optional('input', max: 0),
        () => RepeatedUrlPositional.withDefault(
          'input',
          defaultValue: [],
          max: 0,
        ),
      ]) {
        expect(() {
          final input = create();
          return _typedPositionalParser(
            mandatory: input is MandatoryPositional<Object?> ? [input] : [],
            discretionary: input is DiscretionaryPositional<Object?>
                ? [input]
                : [],
          );
        }, throwsA(isA<MambaRegistryError>()));
      }
    });
    test('file suffixes are retained and restrict parser acceptance', () {
      final suffixes = ['.txt', '.tar.gz'];
      final input = FilePathPositional('input', suffixes: suffixes);
      expect(identical(input.suffixes, suffixes), isTrue);
      const constant = FilePathPositional('constant', suffixes: ['.txt']);
      expect(() => constant.suffixes.clear(), throwsUnsupportedError);
      expect(
        _typedPositionalParser(mandatory: [input])
            .parse(['read', 'report.tar.gz'])
            .$2(input),
        'report.tar.gz',
      );
    });
  });

  group('URL scheme configuration', () {
    test('URL declarations retain const-friendly optional allowlists', () {
      const input = UrlOption('url', allowedSchemes: ['HTTPS']);
      const positional = UrlPositional('url', allowedSchemes: ['custom+v1']);
      const repeated = RepeatableUrlOption('urls', allowedSchemes: ['HTTPS']);
      const positionals = RepeatedUrlPositional(
        'urls',
        allowedSchemes: ['HTTPS'],
      );
      expect(input.allowedSchemes, ['HTTPS']);
      expect(positional.allowedSchemes, ['custom+v1']);
      expect(repeated.allowedSchemes, ['HTTPS']);
      expect(positionals.allowedSchemes, ['HTTPS']);
      expect(const UrlOption('any').allowedSchemes, isNull);
      final schemes = ['https'];
      final retained = UrlOption('url', allowedSchemes: schemes);
      expect(identical(retained.allowedSchemes, schemes), isTrue);
    });
  });

  group('URL values', () {
    for (final entry in _urlForms.entries) {
      test('URL structure: ${entry.key}', () {
        final value = UrlValue.parse(entry.value);
        expect(value.original, entry.value);
        expect(value.uri.hasScheme, isTrue);
        expect(value.uri.host, isNotEmpty);
      });
    }

    test(
      'URL value equality and display use exact text and redact all data',
      () {
        final first = UrlValue.parse('https://EXAMPLE.com/?token=fixture');
        final same = UrlValue.parse(first.original);
        final normalized = UrlValue.parse('https://example.com/?token=fixture');
        expect(first, same);
        expect(first.hashCode, same.hashCode);
        expect(first, isNot(normalized));
        expect(first, isNot('https://EXAMPLE.com/?token=fixture'));
        expect(first.toString(), '[URL]');
        expect(
          () => UrlValue.parse('https://example.com/?token=fixture%'),
          throwsA(
            isA<FormatException>()
                .having((error) => error.source, 'source', isNull)
                .having(
                  (error) => error.toString(),
                  'safe display',
                  isNot(contains('fixture')),
                ),
          ),
        );
      },
    );

    test('URL structural delimiters remain unchanged in original text', () {
      for (final text in [
        'https://example.com?',
        'https://example.com#',
        'https://example.com?#',
        'HTTPS://EXAMPLE.COM./a%2fb?x=1&x=&flag&&#',
        'custom-1.2://localhost:0/?next=/path?x=1',
        'https://[::1]:00080/',
        'https://[::ffff:192.0.2.1]/',
        'ssh://用户@example.com/路径',
      ]) {
        expect(UrlValue.parse(text).original, text);
      }
    });

    test(
      'URL validation rejects malformed and unsupported structures safely',
      () {
        final invalid = [
          '',
          'example.com/path',
          '//example.com/path',
          '/path?q=x',
          'mailto:user@example.com',
          'urn:isbn:123',
          'https:///path',
          'https://',
          'https://example.com:',
          'https://example.com:-1',
          'https://example.com:65536',
          'https://example.com:abc',
          'https://example.com/%',
          'https://example.com/%2',
          'https://example.com/%GG',
          'https://example.com/a b',
          'https://example.com/\t',
          'https://example.com/\n',
          'https://example.com/\u0000',
          'https://example.com/\u0085',
          'https://example.com/\u00a0',
          r'https://example.com/a\b',
          'https://bücher.example/path',
          'https://exa_mple.com',
          'https://-example.com',
          'https://example-.com',
          'https://a..com',
          'https://256.1.1.1',
          'https://1.2.3',
          'https://[::1',
          'https://::1/',
          'https://[not-ip]/',
          'https://[fe80::1%25eth0]/',
          'https://[v1.ab]/',
          'https://user@@example.com/',
          'https://example.com/a[bad]',
          'https://example.com/{bad}',
          'https://example.com/\uD800',
          'https://[::1]extra/',
          'https://[::1]:bad/',
          'https://./',
          'https://${'a' * 64}.example/',
          'https://${List.filled(4, 'a' * 63).join('.')}/',
          'https://example.com:${'9' * 100}/',
          '1bad://example.com',
          'bad_scheme://example.com',
        ];
        for (final text in invalid) {
          expect(
            () => UrlValue.parse(text),
            throwsFormatException,
            reason: text,
          );
        }
      },
    );

    test('DNS and port limits accept their valid boundary neighbors', () {
      final maximumHost = '${'a' * 63}.${'b' * 63}.${'c' * 63}.${'d' * 61}';
      for (final text in [
        'https://${'a' * 63}.example/',
        'https://$maximumHost/',
        'https://$maximumHost./',
        'https://127.0.0.1/',
        'https://[0:0:0:0:0:0:0:1]/',
        'https://example.com:0',
        'https://example.com:1',
        'https://example.com:65535',
      ]) {
        expect(UrlValue.parse(text).original, text);
      }
    });

    test(
      'URL value retains original spelling and exposes parsed components',
      () {
        final value = UrlValue.parse(
          'HTTPS://EXAMPLE.com/search?q=mamba#results',
        );
        expect(value.original, 'HTTPS://EXAMPLE.com/search?q=mamba#results');
        expect(value.uri.scheme, 'https');
        expect(value.uri.host, 'example.com');
        expect(value.uri.path, '/search');
        expect(value.uri.query, 'q=mamba');
        expect(value.uri.fragment, 'results');
      },
    );
  });

  group('File path options', () {
    test('all file forms enforce lexical filenames for argv and defaults', () {
      final optional = FilePathOption('optional');
      final required = FilePathOption.required('required');
      final fallback = FilePathOption.withDefault(
        'fallback',
        defaultValue: './default.txt',
      );
      final repeated = RepeatableFilePathOption('repeated', unique: true);
      final requiredRepeated = RepeatableFilePathOption.required(
        'required-repeated',
      );
      final defaultRepeated = RepeatableFilePathOption.withDefault(
        'default-repeated',
        defaultValue: ['./default.txt'],
      );
      final values =
          _pathUrlParser([
            optional,
            required,
            fallback,
            repeated,
            requiredRepeated,
            defaultRepeated,
          ]).parse([
            '--required=./source.txt',
            '--required-repeated=./source.txt',
            '--repeated=./one.txt',
          ]).$2;
      expect(values(optional), isNull);
      expect(values(required), './source.txt');
      expect(values(fallback), './default.txt');
      expect(values(repeated), ['./one.txt']);
      expect(values(requiredRepeated), ['./source.txt']);
      expect(values(defaultRepeated), ['./default.txt']);
      expect(() => values(repeated)!.add('./two.txt'), throwsUnsupportedError);
      expect(
        () => _pathUrlParser([
          FilePathOption.withDefault('file', defaultValue: 'folder/'),
        ]),
        throwsA(isA<MambaRegistryError>()),
      );
      expect(
        () => _pathUrlParser([
          RepeatableFilePathOption.withDefault(
            'files',
            defaultValue: ['a.txt', 'folder/'],
          ),
        ]),
        throwsA(isA<MambaRegistryError>()),
      );
    });
    test('accepts ordinary final filenames and preserves text', () {
      final file = FilePathOption('file');
      final parser = _pathUrlParser([file]);
      for (final text in [
        'report.txt',
        'archive.tar.gz',
        '.config.json',
        'README',
        '.env',
        'report.',
        'folder.ext/README',
        r'C:.env',
        r'C:\reports\file.txt',
      ]) {
        expect(parser.parse(['--file=$text']).$2(file), text);
      }
      for (final text in ['.', '..', 'folder.ext/', r'\\server\share.txt']) {
        expect(
          () => parser.parse(['--file=$text']),
          throwsA(isA<MambaParseException>()),
          reason: text,
        );
      }
    });
  });

  group('Folder path options', () {
    test('extended folders reject empty interior components', () {
      final folder = FolderPathOption('folder');
      final parser = _pathUrlParser([folder]);
      for (final text in [
        r'\\?\C:\a\\b\',
        r'\\?\C:\\a\',
        r'\\?\C:\a\\',
        r'\\?\UNC\server\share\a\\b\',
        r'\\?\UNC\server\share\\a\',
        r'\\?\UNC\server\share\\',
      ]) {
        expect(
          () => parser.parse(['--folder=$text']),
          throwsA(isA<MambaParseException>()),
        );
        expect(
          () => _pathUrlParser([
            FolderPathOption.withDefault('folder', defaultValue: text),
          ]),
          throwsA(isA<MambaRegistryError>()),
        );
      }
      for (final text in [
        r'\\?\C:\',
        r'\\?\C:\a\',
        r'\\?\UNC\server\share\',
        r'\\?\UNC\server\share\a\',
        r'\\?\C:\NUL\',
        r'\\?\C:\trailing.\',
        '\\\\?\\C:\\trailing \\',
      ]) {
        expect(parser.parse(['--folder=$text']).$2(folder), text);
      }
    });
    test('folder device names retain significant Unicode whitespace', () {
      final folder = FolderPathOption('folder');
      final parser = _pathUrlParser([folder]);
      for (final text in ['C:\\NUL\u00a0\\', 'C:\\COM1\u2003\\']) {
        expect(parser.parse(['--folder=$text']).$2(folder), text);
        final fallback = FolderPathOption.withDefault(
          'folder',
          defaultValue: text,
        );
        expect(_pathUrlParser([fallback]).parse([]).$2(fallback), text);
      }
      expect(
        () => parser.parse(['--folder=C:\\NUL \\']),
        throwsA(isA<MambaParseException>()),
      );
    });
    for (final entry in _folderForms.entries) {
      test(
        'folder structure through scalar and repeated forms: ${entry.key}',
        () {
          final folder = FolderPathOption('folder');
          final folders = RepeatableFolderPathOption('folders');
          final required = FolderPathOption.required('source');
          final requiredRepeated = RepeatableFolderPathOption.required(
            'sources',
          );
          final fallback = FolderPathOption.withDefault(
            'output',
            defaultValue: entry.value,
          );
          final repeatedFallback = RepeatableFolderPathOption.withDefault(
            'outputs',
            defaultValue: [entry.value],
          );
          final values =
              _pathUrlParser([
                folder,
                folders,
                required,
                requiredRepeated,
                fallback,
                repeatedFallback,
              ]).parse([
                '--folder=${entry.value}',
                '--folders=${entry.value}',
                '--source=${entry.value}',
                '--sources=${entry.value}',
              ]).$2;
          expect(values(folder), entry.value);
          expect(values(folders), [entry.value]);
          expect(values(required), entry.value);
          expect(values(requiredRepeated), [entry.value]);
          expect(values(fallback), entry.value);
          expect(values(repeatedFallback), [entry.value]);
        },
      );
    }
    test('all folder forms enforce separators for argv and defaults', () {
      final optional = FolderPathOption('optional');
      final required = FolderPathOption.required('required');
      final fallback = FolderPathOption.withDefault(
        'fallback',
        defaultValue: './default/',
      );
      final repeated = RepeatableFolderPathOption('repeated', unique: true);
      final requiredRepeated = RepeatableFolderPathOption.required(
        'required-repeated',
      );
      final defaultRepeated = RepeatableFolderPathOption.withDefault(
        'default-repeated',
        defaultValue: ['./default/'],
      );
      final parser = _pathUrlParser([
        optional,
        required,
        fallback,
        repeated,
        requiredRepeated,
        defaultRepeated,
      ]);
      final values = parser.parse([
        '--required=./source/',
        '--required-repeated=./source/',
        '--repeated=./one/',
      ]).$2;
      expect(values(optional), isNull);
      expect(values(required), './source/');
      expect(values(fallback), './default/');
      expect(values(repeated), ['./one/']);
      expect(values(requiredRepeated), ['./source/']);
      expect(values(defaultRepeated), ['./default/']);
      expect(() => values(repeated)!.clear(), throwsUnsupportedError);
      expect(
        () => parser.parse([
          '--required=./source/',
          '--required-repeated=./source/',
          '--repeated=./one/',
          '--repeated=./one/',
        ]),
        throwsA(isA<MambaParseException>()),
      );
      expect(
        () => _pathUrlParser([
          FolderPathOption.withDefault('folder', defaultValue: 'folder'),
        ]),
        throwsA(isA<MambaRegistryError>()),
      );
      expect(
        () => _pathUrlParser([
          RepeatableFolderPathOption.withDefault(
            'folders',
            defaultValue: ['ok/', 'folder'],
          ),
        ]),
        throwsA(isA<MambaRegistryError>()),
      );
    });
    test(
      'requires a dialect-valid trailing separator without rewriting text',
      () {
        final folder = FolderPathOption('folder');
        final parser = _pathUrlParser([folder]);
        for (final text in [
          '/',
          './',
          '../',
          'folder.ext/',
          '/tmp/folder/',
          r'C:\folder\',
          'C:/folder/',
          r'\\server\share\',
          r'\\?\C:\folder\',
          r'\\?\UNC\server\share\',
        ]) {
          expect(parser.parse(['--folder=$text']).$2(folder), text);
        }
        for (final text in [
          'folder',
          '.',
          '..',
          'C:',
          r'C:\folder',
          '/tmp/literal\\',
          r'./literal\',
          r'\\?\C:\folder/',
        ]) {
          expect(
            () => parser.parse(['--folder=$text']),
            throwsA(isA<MambaParseException>()),
            reason: text,
          );
        }
      },
    );
  });

  group('File path structures', () {
    for (final entry in _fileForms.entries) {
      test(
        'path structure through scalar and repeated forms: ${entry.key}',
        () {
          final path = FilePathOption('path');
          final paths = RepeatableFilePathOption('paths');
          final requiredPath = FilePathOption.required('source');
          final requiredPaths = RepeatableFilePathOption.required('sources');
          final defaultPath = FilePathOption.withDefault(
            'output',
            defaultValue: entry.value,
          );
          final defaultPaths = RepeatableFilePathOption.withDefault(
            'outputs',
            defaultValue: [entry.value],
          );
          final values =
              _pathUrlParser([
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
        },
      );
    }

    test('file option rejects malformed paths in the inferred dialect', () {
      final path = FilePathOption('file');
      final parser = _pathUrlParser([path]);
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
      'file option preserves Windows path text through its retained handle',
      () {
        final path = FilePathOption('file', short: 'f');
        final valueOf = _pathUrlParser([path])
            .parse(['--file', r'C:\Users\Ada\My Documents\report.txt'])
            .$2;
        final String? result = valueOf(path);
        expect(result, r'C:\Users\Ada\My Documents\report.txt');
      },
    );
  });

  group('URL options', () {
    for (final entry in _urlForms.entries) {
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
            _pathUrlParser([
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
  });

  group('File/folder/URL integration', () {
    test(
      'unique repeated options reject duplicates without echoing values',
      () {
        final paths = RepeatableFilePathOption('path', unique: true);
        final urls = RepeatableUrlOption('url', unique: true);
        final parser = _pathUrlParser([paths, urls]);
        for (final args in [
          ['--path=./one.txt', '--path=./one.txt'],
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
          '--path=./one.txt',
          '--path=one.txt',
        ]).$2;
        expect(values(paths), ['./one.txt', 'one.txt']);
        expect(values(urls), hasLength(2));
      },
    );

    test('registry rejects invalid paths and duplicate unique defaults', () {
      final duplicate = UrlValue.parse('https://example.com');
      for (final option in <Option<Object?>>[
        FilePathOption.withDefault('path', defaultValue: ''),
        FilePathOption.withDefault('path', defaultValue: r'C:\NUL.txt'),
        RepeatableFilePathOption.withDefault(
          'paths',
          defaultValue: ['./ok.txt', ''],
        ),
        RepeatableFilePathOption.withDefault(
          'paths',
          unique: true,
          defaultValue: ['./same.txt', './same.txt'],
        ),
        RepeatableUrlOption.withDefault(
          'urls',
          unique: true,
          defaultValue: [duplicate, UrlValue.parse(duplicate.original)],
        ),
      ]) {
        expect(
          () => _pathUrlParser([option]),
          throwsA(isA<MambaRegistryError>()),
        );
      }
    });

    test('scalar and repeated declarations retain typed omission and default rules', () {
      final path = FilePathOption('path');
      final url = UrlOption('url');
      final requiredPath = FilePathOption.required('source');
      final requiredUrl = UrlOption.required('endpoint');
      final fallbackPath = FilePathOption.withDefault(
        'output',
        defaultValue: './out.txt',
      );
      final fallbackUrl = UrlOption.withDefault(
        'remote',
        defaultValue: UrlValue.parse('https://example.com/default'),
      );
      final paths = RepeatableFilePathOption('include');
      final urls = RepeatableUrlOption('mirror');
      final requiredPaths = RepeatableFilePathOption.required('sources');
      final requiredUrls = RepeatableUrlOption.required('endpoints');
      final defaultPaths = RepeatableFilePathOption.withDefault(
        'outputs',
        defaultValue: ['./fallback.txt'],
      );
      final defaultUrls = RepeatableUrlOption.withDefault(
        'remotes',
        defaultValue: [UrlValue.parse('https://example.com/fallback')],
      );
      final parser = _pathUrlParser([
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
        '--source=./in.txt',
        '--endpoint=https://example.com',
        '--sources=./one.txt',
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
      expect(source, './in.txt');
      expect(endpoint.original, 'https://example.com');
      expect(valueOf(fallbackPath), './out.txt');
      expect(valueOf(fallbackUrl).original, 'https://example.com/default');
      expect(sources, ['./one.txt']);
      expect(endpoints.single.original, 'https://example.com/one');
      expect(valueOf(defaultPaths), ['./fallback.txt']);
      expect(
        valueOf(defaultUrls).single.original,
        'https://example.com/fallback',
      );
      final explicit = parser.parse([
        ...args,
        '--outputs=./a.txt',
        '--outputs=./b.txt',
        '--remotes=https://example.com/a',
        '--remotes=https://example.com/b',
      ]).$2;
      expect(explicit(defaultPaths), ['./a.txt', './b.txt']);
      expect(explicit(defaultUrls).map((value) => value.original), [
        'https://example.com/a',
        'https://example.com/b',
      ]);
      expect(
        () => explicit(defaultPaths).add('./c.txt'),
        throwsUnsupportedError,
      );
      expect(() => explicit(defaultUrls).clear(), throwsUnsupportedError);
    });

    test('metadata and converters distinguish path/URL without disclosing defaults', () {
      final text = 'https://example.com/private?token=fixture-private';
      final registry = _pathUrlRegistry([
        FilePathOption.withDefault(
          'file',
          defaultValue: './output.txt',
          short: 'f',
        ),
        UrlOption.withDefault(
          'url',
          defaultValue: UrlValue.parse(text),
          short: 'u',
        ),
        RepeatableFilePathOption('include', unique: true),
        RepeatableUrlOption.withDefault(
          'mirrors',
          unique: true,
          defaultValue: [UrlValue.parse(text)],
        ),
        const FilePathOption('hidden-path', hidden: true),
        const UrlOption('hidden-url', hidden: true),
        const FolderPathOption('folder'),
      ]);
      final record = registry.toRecord();
      expect(record.options!.map((item) => item.valueType), [
        'file',
        'url',
        'file',
        'url',
        'file',
        'url',
        'folder',
      ]);
      expect(record.options![0].defaultValue, './output.txt');
      expect(record.options![1].defaultValue, '[URL]');
      expect(record.options![2].unique, isTrue);
      expect(record.options![2].repeatable, isTrue);
      expect(record.options![3].defaultValue, '[URL]');
      expect(record.options![0].pattern, FilePathValidated.syntax.pattern);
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
      expect(outputs.last, contains('--hidden-path&='));
      expect(outputs.last, contains('--hidden-url&='));
      expect(CarapaceSpecConverter(record).convert(), contains(r'$files'));
    });

    test('compatible propagation overrides preserve both retained handles', () {
      final inheritedPath = FilePathOption('path');
      final inheritedUrl = RepeatableUrlOption('url');
      final localPath = FilePathOption('path');
      final localUrl = RepeatableUrlOption('url');
      final registry = CommandRegistry.create(
        'tool',
        'Tool.',
        commands: [
          fixtures.TestGroupCommand(
            'group',
            [
              fixtures.TestCommand(
                'child',
                'Child.',
                options: [localPath, localUrl],
              ),
            ],
            'Group.',
            propagatedOptions: [inheritedPath, inheritedUrl],
          ),
        ],
      );
      final values = Parser(registry).parse([
        'group',
        '--path=./input.txt',
        'child',
        '--url=https://example.com',
      ]).$2;
      expect(values(inheritedPath), './input.txt');
      expect(values(localPath), './input.txt');
      expect(values(inheritedUrl)?.single.original, 'https://example.com');
      expect(values(localUrl), values(inheritedUrl));
    });

    test(
      'same String output cannot override path semantics with plain text',
      () {
        for (final replacement in <Option<Object?>>[
          StringOption('path'),
          RepeatableFilePathOption('path'),
          FolderPathOption('path'),
          UrlOption('path'),
          FilePathOption.required('path'),
        ]) {
          expect(
            () => CommandRegistry.create(
              'tool',
              'Tool.',
              commands: [
                fixtures.TestGroupCommand(
                  'group',
                  [
                    fixtures.TestCommand(
                      'child',
                      'Child.',
                      options: [replacement],
                    ),
                  ],
                  'Group.',
                  propagatedOptions: [FilePathOption('path')],
                ),
              ],
            ),
            throwsA(isA<MambaRegistryError>()),
          );
        }
      },
    );

    test('required forms reject omission and invalid repeated occurrences', () {
      for (final option in <Option<Object?>>[
        FilePathOption.required('input'),
        FolderPathOption.required('input'),
        UrlOption.required('input'),
        RepeatableFilePathOption.required('input'),
        RepeatableFolderPathOption.required('input'),
        RepeatableUrlOption.required('input'),
      ]) {
        final parser = Parser(_pathUrlRegistry([option]));
        expect(() => parser.parse([]), throwsA(isA<MambaParseException>()));
        expect(parser.parse(['--help']).help, isTrue);
      }
      final parser = Parser(
        _pathUrlRegistry([
          RepeatableFilePathOption('path'),
          RepeatableUrlOption('url'),
        ]),
      );
      expect(
        () => parser.parse(['--path=./ok.txt', r'--path=C:\NUL.txt']),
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
        final path = FilePathOption('path', short: 'p');
        final url = UrlOption('url', short: 'u');
        final paths = RepeatableFilePathOption('paths', short: 'i');
        final urls = RepeatableUrlOption('urls', short: 'm');
        final values = Parser(_pathUrlRegistry([path, url, paths, urls]))
            .parse([
              '-p',
              './first.txt',
              '--path=./last.txt',
              '--url',
              'ftp://example.com/first',
              '-u=https://example.com/last',
              '-i=--help.txt',
              '--paths',
              './two.txt',
              '--paths=./two.txt',
              '-m',
              'https://example.com/a',
              '--urls=https://example.com/a',
            ])
            .$2;
        expect(values(path), './last.txt');
        expect(values(url)?.original, 'https://example.com/last');
        expect(values(paths), ['--help.txt', './two.txt', './two.txt']);
        expect(values(urls)?.map((value) => value.original), [
          'https://example.com/a',
          'https://example.com/a',
        ]);
        expect(() => values(paths)!.clear(), throwsUnsupportedError);
        expect(() => values(urls)!.clear(), throwsUnsupportedError);
      },
    );

    test('fallback lists are retained but parsed defaults stay immutable', () {
      final originalPaths = ['./fallback.txt'];
      final originalUrls = [UrlValue.parse('https://example.com/fallback')];
      final paths = RepeatableFilePathOption.withDefault(
        'paths',
        defaultValue: originalPaths,
      );
      final urls = RepeatableUrlOption.withDefault(
        'urls',
        defaultValue: originalUrls,
      );
      expect(identical(paths.defaultValue, originalPaths), isTrue);
      expect(identical(urls.defaultValue, originalUrls), isTrue);
      final values = Parser(_pathUrlRegistry([paths, urls])).parse([]).$2;
      originalPaths.clear();
      originalUrls.clear();
      expect(values(paths), ['./fallback.txt']);
      expect(values(urls).single.original, 'https://example.com/fallback');
      expect(() => values(paths).clear(), throwsUnsupportedError);
      expect(() => values(urls).clear(), throwsUnsupportedError);
      final emptyPaths = RepeatableFilePathOption.withDefault(
        'paths',
        defaultValue: [],
      );
      final emptyUrls = RepeatableUrlOption.withDefault(
        'urls',
        defaultValue: [],
      );
      final empty = Parser(_pathUrlRegistry([emptyPaths, emptyUrls]))
          .parse([])
          .$2;
      expect(empty(emptyPaths), isEmpty);
      expect(empty(emptyUrls), isEmpty);
    });

    test('file device-name checks preserve significant Unicode whitespace', () {
      final path = FilePathOption('path');
      final parser = Parser(_pathUrlRegistry([path]));
      for (final text in [
        'C:\\NUL\u00a0.txt',
        'C:\\COM1\u2003.txt',
        'C:\\report.txt\u00a0',
        'C:\\report\u00a0.txt',
      ]) {
        expect(parser.parse(['--path=$text']).$2(path), text);
        final fallback = FilePathOption.withDefault('path', defaultValue: text);
        expect(
          Parser(_pathUrlRegistry([fallback])).parse([]).$2(fallback),
          text,
        );
      }
      expect(
        () => parser.parse(['--path=C:\\NUL .txt']),
        throwsA(isA<MambaParseException>()),
      );
    });

    test(
      'file inference preserves ambiguous POSIX and extended Windows spellings',
      () {
        final option = FilePathOption('path');
        final parser = Parser(_pathUrlRegistry([option]));
        for (final text in [
          'CON.txt',
          ' .txt',
          '"literal quotes".txt',
          '/tmp/tab\tnewline\n.txt',
          r'/tmp/folder\bad:name.txt',
          r'./folder\bad:name.txt',
          r'../folder\bad:name.txt',
          r'$HOME/reports.txt',
          r'%USERPROFILE%\reports.txt',
          r'C:\reports/2026\report.txt',
          r'C:report.txt',
          r'\\?\C:\NUL.txt',
          r'\\?\C:\trailing..txt',
          '\\\\?\\C:\\trailing .txt',
          r'\\?\unc\server\share\trailing..txt',
          '/tmp/${'long' * 300}/file.txt',
          'C:\\${'long' * 300}\\file.txt',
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
            () =>
                Parser(_pathUrlRegistry([option])).parse(['--url=$sensitive%']),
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
          RepeatableUrlOption.withDefault(
            'url',
            unique: true,
            defaultValue: [],
          ),
        ]) {
          expect(
            () =>
                Parser(_pathUrlRegistry([option]))
                    .parse(['--url=$sensitive', '--url=$sensitive']),
            throwsA(isA<MambaParseException>()),
          );
        }
      },
    );

    test('seeded generated paths and URLs preserve text and reject invalid mutations', () {
      final random = Random(7751);
      final path = FilePathOption('path');
      final url = UrlOption('url');
      final parser = Parser(_pathUrlRegistry([path, url]));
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
  });

  group('CompletionCommand', () {
    group('metadata', () {
      test('describes the completion command', () {
        final command = CompletionCommand();

        expect(command.name, 'completion');
        expect(
          command.shortDescription,
          'Generate completion for various shells',
        );
      });

      test('declares the shell and path inputs it reads', () {
        final command = CompletionCommand();

        expect(command.mandatoryPositionals, [CompletionCommand.shellInput]);
        expect(command.discretionaryPositionals, [CompletionCommand.pathInput]);
      });
    });

    group('a caller-supplied destination', () {
      test('receives the generated script for the selected shell', () {
        final createdPaths = <String>[];
        final createdContents = <String>[];
        final command = TestCompletionCommand(createdPaths, createdContents);

        command.run(
          createCompletionInputs(ShellCompletion.bash, path: './rig.bash'),
          const [],
        );

        expect(createdPaths, ['./rig.bash']);
        expect(
          createdContents.single,
          contains('complete -F _rig_completion rig'),
        );
      });

      test('receives an empty path when no destination is supplied', () {
        final createdPaths = <String>[];
        final command = TestCompletionCommand(createdPaths);

        command.run(createCompletionInputs(ShellCompletion.fish), const []);

        expect(createdPaths, ['']);
      });
    });

    group('preset', () {
      test('writes generated completion content for every shell by default', () {
        final directory = Directory.systemTemp.createTempSync(
          'mamba_completion_test_',
        );
        addTearDown(() => directory.deleteSync(recursive: true));

        final completionCommand = CompletionCommand.preset(createFile: null);
        completionCommand.registryRecord = CommandRegistry.create(
          TestCompletionCommand.commandName,
          'A test command.',
          flags: [CompletionCommand.forceInput],
        ).toRecord();
        final cases = [
          (
            shell: ShellCompletion.bash,
            fileName: 'rig.bash',
            marker: 'complete -F _rig_completion rig',
          ),
          (
            shell: ShellCompletion.zsh,
            fileName: 'rig.zsh',
            marker: 'compdef _rig rig',
          ),
          (
            shell: ShellCompletion.fish,
            fileName: 'rig.fish',
            marker: '# Completion for rig: A test command.',
          ),
          (
            shell: ShellCompletion.powershell,
            fileName: 'rig.ps1',
            marker: "-CommandName 'rig'",
          ),
          (
            shell: ShellCompletion.carapace,
            fileName: 'rig.yaml',
            marker: 'name: "rig"',
          ),
        ];

        for (final testCase in cases) {
          final path =
              '${directory.path}${Platform.pathSeparator}${testCase.fileName}';
          completionCommand.run(
            createCompletionInputs(testCase.shell, path: path),
            const [],
          );

          expect(File(path).readAsStringSync(), contains(testCase.marker));
        }
      });

      final completionCommand = TestCompletionCommand([]);

      group('with no path', () {
        for (final shell in ShellCompletion.values) {
          test('hands the callback an empty path for ${shell.name}', () {
            final createdContents = <String>[];
            final command = TestCompletionCommand([], createdContents);

            command.run(createCompletionInputs(shell), const []);

            expect(command.createdPaths, ['']);
            expect(createdContents.single, isNotEmpty);
          });
        }

        test('rejects a missing destination when no writer is supplied', () {
          final command = CompletionCommand.preset(createFile: null);
          command.registryRecord = CommandRegistry.create(
            TestCompletionCommand.commandName,
            'A test command.',
          ).toRecord();

          expect(
            () => command.run(
              createCompletionInputs(ShellCompletion.bash),
              const [],
            ),
            throwsA(
              isA<MambaException>().having(
                (error) => error.message,
                'message',
                contains('destination path is required'),
              ),
            ),
          );
        });
      });

      group('with an invalid path', () {
        final cases = [
          (shell: ShellCompletion.bash, path: 'ffff.fish', extension: '.bash'),
          (shell: ShellCompletion.zsh, path: 'ffff.h', extension: '.zsh'),
          (shell: ShellCompletion.fish, path: 'ffff.fish', extension: '.fish'),
          (
            shell: ShellCompletion.powershell,
            path: 'ffff.4sh',
            extension: '.ps1',
          ),
          (
            shell: ShellCompletion.carapace,
            path: 'ffff.3g',
            extension: '.yaml',
          ),
        ];

        for (final $case in cases) {
          test('rejects ${$case.path} for ${$case.shell.name}', () {
            expect(
              () => completionCommand.run(
                createCompletionInputs($case.shell, path: $case.path),
                const [],
              ),
              throwsA(
                isA<MambaException>().having(
                  (exception) => exception.message,
                  'message',
                  'When shell is ${$case.shell.name} the path must end in ${$case.extension} and must have ${completionCommand.registryRecord.name} in the file name',
                ),
              ),
            );
          });
        }
      });

      group('The command name belongs to the file name', () {
        test(
          'rejects a path that only places the command name in the extension',
          () {
            expect(
              () => completionCommand.run(
                createCompletionInputs(
                  ShellCompletion.bash,
                  path: 'ffff.${TestCompletionCommand.commandName}',
                ),
                const [],
              ),
              throwsA(isA<MambaException>()),
            );
          },
        );

        test('rejects a correctly extended path without the command name', () {
          expect(
            () => completionCommand.run(
              createCompletionInputs(ShellCompletion.bash, path: 'ffff.bash'),
              const [],
            ),
            throwsA(isA<MambaException>()),
          );
        });
      });

      group('with a valid path', () {
        final cases = [
          (
            shell: ShellCompletion.bash,
            path: './ffff${TestCompletionCommand.commandName}.bash',
          ),
          (
            shell: ShellCompletion.zsh,
            path: './ffff${TestCompletionCommand.commandName}.zsh',
          ),
          (
            shell: ShellCompletion.fish,
            path: './ffff${TestCompletionCommand.commandName}.fish',
          ),
          (
            shell: ShellCompletion.powershell,
            path: './ffff${TestCompletionCommand.commandName}.ps1',
          ),
          (
            shell: ShellCompletion.carapace,
            path: './ffff${TestCompletionCommand.commandName}.yaml',
          ),
        ];

        for (final $case in cases) {
          test('uses ${$case.path} for ${$case.shell.name}', () {
            completionCommand.createdPaths.clear();
            final output = completionCommand.run(
              createCompletionInputs($case.shell, path: $case.path),
              const [],
            );

            expect(completionCommand.createdPaths, [$case.path]);
            expect(
              output,
              'Created completion ${$case.shell.name} in ${$case.path}',
            );
          });
        }
      });
    });
  });

  group("GroupCommand", () {
    test(
      'callChildRun reuses reader and trailing tokens without child lifecycle',
      () async {
        final input = StringOption.required('label');
        final leaf = _DirectRunProbe(input);
        final inner = TestGroupCommand(
          'inner',
          [leaf],
          aliases: const [Alias('i')],
          defaultSubCommandPath: ['leaf-alias'],
        );
        final outer = TestGroupCommand('outer', [inner]);
        final reader = Parser(
          CommandRegistry.create('tool', 'Tool.', options: [input]),
        ).parse(['--label=direct']).$2;
        final trailing = ['--raw', 'value'];
        expect(
          await outer.callChildRun(['i'], reader, trailing),
          'direct:--raw,value',
        );
        expect(identical(leaf.reader, reader), isTrue);
        expect(identical(leaf.trailing, trailing), isTrue);
        expect(leaf.events, ['run']);

        leaf.events.clear();
        final result = await Executor(
          'tool',
          'Tool.',
          '1.0.0',
          [outer],
          defaultCommandPath: ['outer', 'i'],
        ).fake().execute(['--label=executor', '--', 'raw']);
        expect(
          result,
          isA<MambaSuccessResult>().having(
            (result) => result.output,
            'output',
            'executor:raw',
          ),
        );
        expect(leaf.events, ['pre', 'run', 'post']);
      },
    );
    final stashPush = _RecordingCommand('push');
    final stashPop = _RecordingCommand('pop');
    final stashCommand = TestChildGroupCommand(
      'stash',
      [stashPush, stashPop],
      aliases: const [Alias('st')],
    );
    final groupCommand = TestGroupCommand('git', [stashCommand]);

    setUp(() {
      stashPush.ran = false;
      stashPush.runCount = 0;
      stashPop.ran = false;
      stashPop.runCount = 0;
      stashCommand.runCount = 0;
    });

    test("calls the run child command", () {
      groupCommand.runChildAtPath(['stash']);

      expect(stashPush.ran, isFalse);
      expect(stashPop.ran, isFalse);
      expect(stashCommand.runCount, 1);
    });

    test("calls the child's child command when path points to it", () {
      groupCommand.runChildAtPath(['stash', 'pop']);

      expect(stashPush.ran, isFalse);
      expect(stashPop.runCount, 1);
      expect(stashCommand.runCount, 0);
    });

    test('resolves aliases in direct child command paths', () async {
      await groupCommand.runChildAtPath(['st']);

      expect(stashCommand.runCount, 1);
    });

    test('runs a relative default subcommand path', () async {
      final git = TestGroupCommand(
        'git',
        [stashCommand],
        defaultSubCommandPath: ['stash', 'pop'],
      );

      await git.run(valueOfWithoutValues, const []);

      expect(stashPop.runCount, 1);
    });

    test('rejects empty default paths', () {
      expect(
        () =>
            TestGroupCommand('git', [stashCommand], defaultSubCommandPath: []),
        throwsA(isA<MambaRegistryError>()),
      );
    });

    test('rejects parent-qualified default paths when run', () async {
      final git = TestGroupCommand(
        'git',
        [stashCommand],
        defaultSubCommandPath: ['git'],
      );

      await expectLater(
        git.run(valueOfWithoutValues, const []),
        throwsA(isA<MambaCommandNotFoundException>()),
      );
    });

    test('runs a child that shares its group name', () async {
      final same = _RecordingCommand('same');
      final group = TestGroupCommand(
        'same',
        [same],
        defaultSubCommandPath: ['same'],
      );

      await group.run(valueOfWithoutValues, const []);

      expect(same.ran, isTrue);
    });

    test('requires child paths to be relative to the group', () {
      expect(
        () => groupCommand.runChildAtPath(['git']),
        throwsA(
          isA<MambaCommandNotFoundException>().having(
            (error) => error.message,
            'message',
            'Command git was not found under git. Available commands: stash',
          ),
        ),
      );
    });

    test('rejects empty runtime paths and unknown child commands', () {
      expect(
        () => groupCommand.runChildAtPath([]),
        throwsA(isA<MambaException>()),
      );
      expect(
        () => groupCommand.runChildAtPath(['missing']),
        throwsA(isA<MambaException>()),
      );
    });

    test('returns no output when no default child is configured', () async {
      expect(await groupCommand.run(valueOfWithoutValues, const []), isNull);
    });

    test(
      'renders help that lists its children when a registry is given',
      () async {
        final stash = _NamedCommand('stash', 'Stash changes.');
        final git = TestGroupCommand('git', [stash]);

        git.help = CommandHelp(
          MambaHelpFormatter(),
          CommandRegistry.create('git', 'Manage changes.', commands: [stash]),
        );
        final output = await git.run(valueOfWithoutValues, const []);

        expect(
          stripAnsi(output!),
          allOf(
            contains('Commands'),
            contains('stash'),
            contains('Stash changes.'),
          ),
        );
      },
    );

    test(
      'renders help for a nested group with the formatter it is given',
      () async {
        final stash = _NamedCommand('stash', 'Stash changes.');
        final remote = TestGroupCommand('remote', []);
        final git = TestGroupCommand('git', [stash, remote]);
        final formatter = _RecordingHelpFormatter();
        final registry = CommandRegistry.create(
          'git',
          'Manage changes.',
          commands: [stash, remote],
        );

        git.help = CommandHelp(formatter, registry);
        await git.run(valueOfWithoutValues, const []);

        expect(formatter.formatted, [registry]);
      },
    );

    test('prefers a default subcommand path over rendering help', () async {
      final stash = _NamedCommand('stash', 'Stash changes.');
      final git = TestGroupCommand(
        'git',
        [stash],
        defaultSubCommandPath: ['stash'],
      );
      final formatter = _RecordingHelpFormatter();
      final registry = CommandRegistry.create(
        'git',
        'Manage changes.',
        commands: [stash],
      );

      git.help = CommandHelp(formatter, registry);
      final output = await git.run(valueOfWithoutValues, const []);

      expect(output, isEmpty);
      expect(formatter.formatted, isEmpty);
    });

    test('rejects empty segments in default paths', () {
      expect(
        () => TestGroupCommand(
          'git',
          [stashCommand],
          defaultSubCommandPath: ['stash', ''],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });
  });

  group('Input definitions', () {
    test('retain identity', () {
      final one = StringOption('one');
      final two = StringOption('two');

      expect(identical(one, two), isFalse);
    });

    test('expose output availability in their types', () {
      final optional = StringOption('optional');
      final required = StringOption.required('required');
      final defaulted = ChoiceOption.withDefault(
        'format',
        choices: OutputFormat.values,
        defaultValue: OutputFormat.yaml,
      );

      expect(optional, isA<OptionalInput<String>>());
      expect(required, isA<RequiredInput<String>>());
      expect(defaulted, isA<DefaultedInput<OutputFormat>>());
    });

    test('positionals expose presence constraints in their types', () {
      final mandatory = NormalPositional('source');
      final discretionary = NormalPositional.optional('destination');

      expect(mandatory, isA<MandatoryPositional<String>>());
      expect(discretionary, isA<DiscretionaryPositional<String?>>());
    });

    test('positional factories preserve typed metadata and values', () {
      final optionalChoice = ChoicePositional.optional<OutputFormat>(
        'format',
        choices: OutputFormat.values,
      );
      final defaultedChoice = ChoicePositional.withDefault(
        'format',
        choices: OutputFormat.values,
        defaultValue: OutputFormat.yaml,
      );
      final optionalFiles = RepeatedStringPositional.optional('files', max: 2);
      final optionalFormats = RepeatedChoicePositional.optional<OutputFormat>(
        'formats',
        choices: OutputFormat.values,
        max: 2,
      );
      final defaultedFormats =
          RepeatedChoicePositional.withDefault<OutputFormat>(
            'formats',
            choices: OutputFormat.values,
            defaultValue: [OutputFormat.yaml],
            max: 2,
          );

      expect(
        (optionalChoice as ChoiceValidated<OutputFormat>).choices,
        OutputFormat.values,
      );
      expect(
        (defaultedChoice as DefaultValue<OutputFormat>).defaultValue,
        OutputFormat.yaml,
      );
      expect((optionalFiles as RepeatedPositionalDefinition).max, 2);
      expect((optionalFormats as RepeatedPositionalDefinition).max, 2);
      expect((defaultedFormats as RepeatedPositionalDefinition).max, 2);

      final values = (optionalFormats as RepeatedPositionalDefinition)
          .freezeValues([OutputFormat.yaml, OutputFormat.json]);
      expect(values, OutputFormat.values);
      expect(
        () => (values as List<OutputFormat>).add(OutputFormat.yaml),
        throwsUnsupportedError,
      );
      expect(
        () => (defaultedFormats as DefaultValue<List<OutputFormat>>)
            .defaultValue
            .add(OutputFormat.json),
        returnsNormally,
      );
    });

    test('option factories preserve availability and constraints', () {
      final requiredString = StringOption.required('name');
      final defaultedString = StringOption.withDefault(
        'label',
        defaultValue: 'stable',
      );
      final requiredInt = IntOption.required('count', range: (min: 1, max: 3));
      final defaultedInt = IntOption.withDefault(
        'port',
        defaultValue: 80,
        range: (min: 1, max: 65535),
      );
      final requiredDouble = DoubleOption.required(
        'ratio',
        range: (min: 0, max: 1),
        step: 0.1,
      );
      final defaultedDouble = DoubleOption.withDefault(
        'scale',
        defaultValue: 1.5,
        range: (min: 1, max: 2),
        step: 0.5,
      );
      final requiredChoice = ChoiceOption.required<OutputFormat>(
        'format',
        choices: OutputFormat.values,
      );
      final defaultedChoice = ChoiceOption.withDefault(
        'output',
        choices: OutputFormat.values,
        defaultValue: OutputFormat.json,
      );

      expect(requiredString, isA<RequiredInput<String>>());
      expect((defaultedString as DefaultValue<String>).defaultValue, 'stable');
      expect((requiredInt as NumericRangeValidated<int>).min, 1);
      expect((requiredInt as NumericRangeValidated<int>).max, 3);
      expect((defaultedInt as DefaultValue<int>).defaultValue, 80);
      expect((requiredDouble as NumericStepValidated).step, 0.1);
      expect((defaultedDouble as DefaultValue<double>).defaultValue, 1.5);
      expect(
        (requiredChoice as ChoiceValidated<OutputFormat>).choices,
        OutputFormat.values,
      );
      expect(
        (defaultedChoice as DefaultValue<OutputFormat>).defaultValue,
        OutputFormat.json,
      );
    });

    test('repeatable option factories append immutable typed values', () {
      final optional = RepeatableStringOption('tag');
      final required = RepeatableIntOption.required(
        'port',
        range: (min: 1, max: 10),
      );
      final defaulted = RepeatableDoubleOption.withDefault(
        'ratio',
        defaultValue: [1.0],
        range: (min: 0, max: 2),
        step: 0.5,
      );
      final requiredChoice = RepeatableChoiceOption.required<OutputFormat>(
        'format',
        OutputFormat.values,
        unique: true,
      );
      final defaultedChoice = RepeatableChoiceOption.withDefault<OutputFormat>(
        'output',
        OutputFormat.values,
        defaultValue: [OutputFormat.yaml],
      );
      final requiredString = RepeatableStringOption.required('file');
      final defaultedString = RepeatableStringOption.withDefault(
        'path',
        defaultValue: ['lib'],
      );
      final defaultedInt = RepeatableIntOption.withDefault(
        'attempt',
        defaultValue: [1],
      );
      final requiredDouble = RepeatableDoubleOption.required('weight');

      expect(optional.appendValue('one', null), ['one']);
      expect(required.appendValue(2, [1]), [1, 2]);
      expect(defaulted.appendValue(2.0, [1.0]), [1.0, 2.0]);
      expect(requiredChoice.unique, isTrue);
      expect(defaultedChoice, isA<DefaultedInput<List<OutputFormat>>>());
      expect(requiredString, isA<RequiredInput<List<String>>>());
      expect(defaultedString, isA<DefaultedInput<List<String>>>());
      expect(defaultedInt, isA<DefaultedInput<List<int>>>());
      expect(requiredDouble, isA<RequiredInput<List<double>>>());
      expect(
        () => (defaulted as DefaultValue<List<double>>).defaultValue.add(2),
        returnsNormally,
      );
    });

    test('accessor factories preserve typed defaults and constraints', () {
      final requiredString = AccessorStringOption.required('host');
      final defaultedString = AccessorStringOption.withDefault(
        'scheme',
        defaultValue: 'https',
      );
      final requiredInt = AccessorIntOption.required('port');
      final defaultedInt = AccessorIntOption.withDefault(
        'attempts',
        defaultValue: 3,
      );
      final requiredDouble = AccessorDoubleOption.required('ratio');
      final defaultedDouble = AccessorDoubleOption.withDefault(
        'scale',
        defaultValue: 1.5,
      );
      final requiredChoice = AccessorChoiceOption.required<OutputFormat>(
        'format',
        choices: OutputFormat.values,
      );
      final defaultedChoice = AccessorChoiceOption.withDefault<OutputFormat>(
        'output',
        choices: OutputFormat.values,
        defaultValue: OutputFormat.yaml,
      );

      expect(requiredString, isA<RequiredInput<String>>());
      expect((defaultedString as DefaultValue<String>).defaultValue, 'https');
      expect((requiredInt as NumericRangeValidated<int>).min, isNull);
      expect((defaultedInt as DefaultValue<int>).defaultValue, 3);
      expect((requiredDouble as NumericStepValidated).step, isNull);
      expect((defaultedDouble as DefaultValue<double>).defaultValue, 1.5);
      expect(
        (requiredChoice as ChoiceValidated<OutputFormat>).choices,
        OutputFormat.values,
      );
      expect(
        (defaultedChoice as DefaultValue<OutputFormat>).defaultValue,
        OutputFormat.yaml,
      );
    });

    test('parsed inputs reject unknown and missing required handles', () {
      final optional = StringOption('optional');
      final required = StringOption.required('required');
      final unknown = StringOption('unknown');
      final valueOf = Parser(
        CommandRegistry.create('tool', 'Tool.', options: [optional, required]),
      ).parse(['--optional=value', '--help']).$2;
      final parsed = valueOf;

      expect(parsed(optional), 'value');
      expect(() => parsed(unknown), throwsStateError);
      expect(() => parsed(required), throwsStateError);
    });

    test('paired groups describe typed map results', () {
      final host = PairStringOption('host');
      final port = PairIntOption('port');
      final optionalPair = PairedOptions<Object>([host, port]);
      final requiredPair = PairedOptions<Object>.required([host, port]);
      expect(optionalPair.options, [host, port]);
      expect(optionalPair.required, isFalse);
      expect(requiredPair.required, isTrue);
    });

    group('Repeated positionals', () {
      test('freeze mandatory and optional string values', () {
        final mandatory = RepeatedStringPositional('sources', max: 2);
        final optional = RepeatedStringPositional.optional(
          'targets',
          max: 2,
        ) as RepeatedPositionalDefinition;

        final mandatoryValues = mandatory.freezeValues(['one', 'two']);
        final optionalValues = optional.freezeValues(['three', 'four']);

        expect(mandatoryValues, ['one', 'two']);
        expect(optionalValues, ['three', 'four']);
        expect(() => mandatoryValues.add('three'), throwsUnsupportedError);
        expect(
          () => (optionalValues as List<String>).add('five'),
          throwsUnsupportedError,
        );
      });
    });

    group('Repeatable options', () {
      test('exposes cardinality and numeric constraints', () {
        final required = RepeatableIntOption.required(
          'required-port',
          range: (min: 1, max: 10),
        );
        final defaulted = RepeatableDoubleOption.withDefault(
          'default-weight',
          defaultValue: [1],
        );
        final optionalInt = RepeatableIntOption(
          'port',
          range: (min: 1, max: 10),
        );
        final optionalDouble = RepeatableDoubleOption(
          'weight',
          range: (min: 0, max: 2),
          step: 0.5,
        );

        expect(required.unique, isFalse);
        expect(defaulted.unique, isFalse);
        expect(optionalInt.min, 1);
        expect(optionalInt.max, 10);
        expect(optionalDouble.min, 0);
        expect(optionalDouble.max, 2);
        expect(optionalDouble.step, 0.5);
      });
    });

    group('Paired options', () {
      test('describes scalar and repeatable pair inputs', () {
        final host = PairStringOption('host');
        final port = PairIntOption('port');
        final optional = PairedOptions<Object>([host, port]);
        final required = PairedOptions<Object>.required([host, port]);
        final ratio = PairDoubleOption(
          'ratio',
          range: (min: 0, max: 1),
          step: 0.1,
        );
        final tags = RepeatablePairStringOption('tag');
        final ports = RepeatablePairIntOption(
          'ports',
          range: (min: 1, max: 10),
        );
        final ratios = RepeatablePairDoubleOption(
          'ratios',
          range: (min: 0, max: 2),
          step: 0.5,
        );

        expect(optional.required, isFalse);
        expect(required.options, [host, port]);
        expect(ratio.min, 0);
        expect(ratio.max, 1);
        expect(ratio.step, 0.1);
        expect(tags.regex.hasMatch('stable'), isTrue);
        expect(ports.min, 1);
        expect(ports.max, 10);
        expect(ratios.min, 0);
        expect(ratios.max, 2);
        expect(ratios.step, 0.5);
      });
    });

    group('Accessors', () {
      test('exposes unconstrained required numeric metadata', () {
        final integer =
            AccessorIntOption.required('port') as NumericRangeValidated<int>;
        final decimal = AccessorDoubleOption.required('ratio');
        final range = decimal as NumericRangeValidated<double>;
        final step = decimal as NumericStepValidated;

        expect(integer.min, isNull);
        expect(integer.max, isNull);
        expect(range.min, isNull);
        expect(range.max, isNull);
        expect(step.step, isNull);
      });
    });

    test('accessor numeric regexes describe parser numeric syntax', () {
      final integer = AccessorIntOption('port').regex;
      final decimal = AccessorDoubleOption('ratio').regex;

      expect(integer.hasMatch('-80'), isTrue);
      expect(integer.hasMatch('+80'), isTrue);
      expect(decimal.hasMatch('-1.5'), isTrue);
      expect(decimal.hasMatch('+1'), isTrue);
    });

    test('rejects negative repeated positional counts', () {
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool.',
          mandatoryPositionals: [
            const RepeatedStringPositional('files', max: -1),
          ],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
      expect(
        () => CommandRegistry.create(
          'tool',
          'Tool.',
          mandatoryPositionals: [
            RepeatedChoicePositional<OutputFormat>(
              'formats',
              choices: OutputFormat.values,
              max: -1,
            ),
          ],
        ),
        throwsA(isA<MambaRegistryError>()),
      );
    });
  });

  group('Input definition analyzer', () {
    test('rejects the retired positional times spelling', () async {
      await expectAnalysis(
        r'''
import 'package:mamba/mamba.dart';

void invalid() {
  print(RepeatedStringPositional('files', times: 2));
}
''',
        expectedDiagnostics: const ['undefined_named_parameter'],
        fileName: 'retired_positional_times_temp.dart',
      );
    });

    test(
      'rejects nullable output and positional presence mismatches',
      () async {
        await expectAnalysis(
          r'''
import 'package:mamba/mamba.dart';
import 'package:mamba/registry.dart';

void invalid(ValueOf valueOf) {
  final optional = StringOption('name');
  final String value = valueOf(optional);
  CommandRegistry.create(
    'tool',
    'Tool.',
    mandatoryPositionals: [NormalPositional.optional('path')],
  );
  print(value);
}
''',
          expectedDiagnostics: const [
            'argument_type_not_assignable',
            'list_element_type_not_assignable',
          ],
          fileName: 'invalid_input_types_temp.dart',
        );
      },
    );
  });

  group('Variadic', () {
    test('defaults the variadic field to absent', () {
      expect(_VariadicCommand().variadic, isNull);
    });

    test('registers a variadic without any positionals', () {
      final extra = NormalVariadic();

      final command = _VariadicCommand(variadic: extra);

      expect(command.mandatoryPositionals, isNull);
      expect(command.discretionaryPositionals, isNull);
      expect(command.variadic, same(extra));
    });

    test('registers a NormalVariadic under variadic', () {
      final extra = NormalVariadic();

      expect(_VariadicCommand(variadic: extra).variadic, same(extra));
    });

    test('registers a ChoiceVariadic under variadic', () {
      final formats = ChoiceVariadic<OutputFormat>(
        choices: OutputFormat.values,
      );

      final command = _VariadicCommand(variadic: formats);

      expect(command.variadic, same(formats));
    });

    test('forwards the variadic through group commands', () {
      final formats = ChoiceVariadic<OutputFormat>(
        choices: OutputFormat.values,
      );

      final group = TestGroupCommand('git', [
        TestCommand('stash'),
      ], variadic: formats);

      expect(group.variadic, same(formats));
    });
  });
}
